import asyncio
import base64
import unittest
from unittest.mock import patch

import orjson
from fastapi import BackgroundTasks
from RTN import parse
from starlette.requests import Request

from comet.api.endpoints.stream import _binge_group, stream
from comet.services.media_search import MediaSearchResult, MediaSearchStatus

CONFIG = base64.b64encode(
    orjson.dumps(
        {
            "debridServices": [{"service": "realdebrid", "apiKey": "test-key"}],
            "enableTorrent": True,
            "deduplicateStreams": False,
        }
    )
).decode()


def _request() -> Request:
    return Request(
        {
            "type": "http",
            "method": "GET",
            "scheme": "http",
            "server": ("comet.test", 80),
            "path": "/stream",
            "query_string": b"",
            "headers": [(b"host", b"comet.test")],
            "client": ("127.0.0.1", 1234),
        }
    )


def _torrent(title: str) -> dict:
    return {
        "parsed": parse(title),
        "title": title,
        "size": 1_500_000_000,
        "seeders": 10,
        "tracker": "test",
        "fileIndex": 0,
        "sources": [],
    }


def _streams_for(episode: int, releases: list[tuple[str, str, bool]]) -> list:
    """Run the stream endpoint for one episode.

    `releases` lists (info_hash, title, cached on realdebrid), best ranked first.
    """
    result = MediaSearchResult(
        status=MediaSearchStatus.OK,
        metadata={"title": "Show"},
        torrents={info_hash: _torrent(title) for info_hash, title, _ in releases},
        ranked_info_hashes=[info_hash for info_hash, _, _ in releases],
        service_cache_status={
            info_hash: {"realdebrid": cached} for info_hash, _, cached in releases
        },
        media_only_id="tt0000001",
        search_season=1,
        search_episode=episode,
    )

    async def fake_search_media(*args, **kwargs):
        return result

    async def run():
        with patch(
            "comet.api.endpoints.stream.search_media", side_effect=fake_search_media
        ):
            return await stream(
                request=_request(),
                media_type="series",
                media_id=f"tt0000001:1:{episode}",
                background_tasks=BackgroundTasks(),
                b64config=CONFIG,
            )

    return orjson.loads(asyncio.run(run()).body)["streams"]


def _binge(stream_obj: dict):
    return stream_obj.get("behaviorHints", {}).get("bingeGroup")


class BingeGroupTests(unittest.TestCase):
    def test_episodes_of_one_release_share_a_group(self):
        episode_one = parse("Show.S01E01.1080p.WEB-DL.DDP5.1.H.264-NTb")
        episode_two = parse("Show.S01E02.1080p.WEB-DL.DDP5.1.H.264-NTb")
        season_pack = parse("Show.S01.1080p.WEB-DL.DDP5.1.H.264-NTb")

        group = _binge_group("realdebrid", episode_one)

        self.assertEqual(group, "comet|realdebrid|1080p|web-dl|ntb")
        self.assertEqual(_binge_group("realdebrid", episode_two), group)
        self.assertEqual(_binge_group("realdebrid", season_pack), group)

    def test_group_tells_apart_service_resolution_quality_and_release_group(self):
        base = parse("Show.S01E01.1080p.WEB-DL.DDP5.1.H.264-NTb")
        group = _binge_group("realdebrid", base)

        others = {
            "service": _binge_group("torrent", base),
            "resolution": _binge_group(
                "realdebrid", parse("Show.S01E01.2160p.WEB-DL.DDP5.1.H.265-NTb")
            ),
            "quality": _binge_group(
                "realdebrid", parse("Show.S01E01.1080p.BluRay.x264-NTb")
            ),
            "release group": _binge_group(
                "realdebrid", parse("Show.S01E01.1080p.WEB-DL.DDP5.1.H.264-FLUX")
            ),
        }
        for attribute, other in others.items():
            with self.subTest(attribute=attribute):
                self.assertNotEqual(other, group)

    def test_missing_attributes_keep_their_slot(self):
        group = _binge_group("realdebrid", parse("Show S01E01"))

        self.assertEqual(group.split("|")[:2], ["comet", "realdebrid"])
        self.assertEqual(len(group.split("|")), 5)


class StreamBingeGroupTests(unittest.TestCase):
    def test_next_episode_autoplays_the_same_kind_of_release(self):
        # What Stremio does at the end of an episode: request the next episode's
        # streams from the same addon and play the first one whose bingeGroup
        # equals the stream being watched.
        episode_one = _streams_for(
            1,
            [
                ("a" * 40, "Show.S01E01.2160p.WEB-DL.DDP5.1.H.265-FLUX", True),
                ("b" * 40, "Show.S01E01.1080p.WEB-DL.DDP5.1.H.264-NTb", True),
            ],
        )
        episode_two = _streams_for(
            2,
            [
                ("c" * 40, "Show.S01E02.2160p.WEB-DL.DDP5.1.H.265-FLUX", True),
                ("d" * 40, "Show.S01E02.1080p.WEB-DL.DDP5.1.H.264-NTb", True),
            ],
        )

        watched = next(s for s in episode_one if "b" * 40 in s.get("url", ""))
        next_stream = next(
            (s for s in episode_two if _binge(s) == _binge(watched)), None
        )

        self.assertIsNotNone(next_stream)
        self.assertIn("/playback/" + "d" * 40 + "/", next_stream["url"])

    def test_uncached_debrid_streams_are_left_out_of_autoplay(self):
        streams = _streams_for(
            1,
            [
                ("a" * 40, "Show.S01E01.1080p.WEB-DL.DDP5.1.H.264-NTb", False),
                ("b" * 40, "Show.S01E01.1080p.WEB-DL.DDP5.1.H.264-NTb", True),
            ],
        )

        debrid = {
            s["url"].split("/playback/")[1][:40]: s for s in streams if "url" in s
        }
        p2p = [s for s in streams if "infoHash" in s]

        self.assertIsNone(_binge(debrid["a" * 40]))
        self.assertEqual(_binge(debrid["b" * 40]), "comet|realdebrid|1080p|web-dl|ntb")
        self.assertEqual(len(p2p), 2)
        for p2p_stream in p2p:
            self.assertEqual(_binge(p2p_stream), "comet|torrent|1080p|web-dl|ntb")


if __name__ == "__main__":
    unittest.main()
