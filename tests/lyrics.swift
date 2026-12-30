import Foundation

// Each lyric site has its own format. These are small invented samples of each one.
func check(_ ok: Bool, _ what: String) { guard ok else { print("FAILED: \(what)"); exit(1) } }
func starts(_ lines: [LyricLine]) -> [Double] { lines.map { $0.startTimeMS.rounded() } }

@main struct Tests {
    static func main() throws {
        let lrc = LRCLIBLyrics.decodeLyrics(input: "[00:01.50] Porch light\n[01:02.00]Long way home\nno time here")
        check(starts(lrc) == [1500, 62000] && lrc.map(\.words) == ["Porch light", "Long way home"], "LRCLIB lines keep their time and words")

        func reply(_ extra: String, instrumental: Bool = false) -> String {
            #"{"id":1,"name":"n","trackName":"t","artistName":"a","albumName":"b","duration":9.5,"instrumental":\#(instrumental),"plainLyrics":null,\#(extra)}"#
        }
        func lines(_ json: String) throws -> [LyricLine] { try JSONDecoder().decode(LRCLIBLyrics.self, from: Data(json.utf8)).lyrics }
        check(try lines(reply(#""syncedLyrics":"[00:02.00] Hi""#)).map(\.words) == ["Hi"], "an LRCLIB answer with null fields still reads")
        check(try lines(reply(#""syncedLyrics":null"#)).isEmpty, "no synced lyrics is empty, not an error")
        check(try lines(reply(#""syncedLyrics":"[00:02.00] Hi""#, instrumental: true)).isEmpty, "an instrumental has no lines")
        let yaml = #"version: \"1.0\"\nlines:\n  - text: Hi there\n    start_ms: 2000\n    words:\n      - {text: Hi, start_ms: 2000}\n      - {text: there, start_ms: 2600, end_ms: 3000}\n"#
        let timed = try lines(reply(#""syncedLyrics":"[00:02.00] Hi there","lyricsfile":"\#(yaml)""#))
        check(timed.first?.wordTimings?.map(\.durationMS) == [600, 400], "LRCLIB word timing wins over plain lines")
        let mixed = "[\(reply(#""syncedLyrics":"[00:02.00] Hi""#)),{\"id\":\"broken\"}]"
        check(try JSONDecoder().decode(PluralLRCLIBLyrics.self, from: Data(mixed.utf8)).lyrics.count == 1, "one broken search result doesn't lose the others")

        let krc = KugouKrcDecoder.parseLyricLines(from: "[ti:x]\n[1000,900]<0,300,0>Some <300,200,0>text")
        check(krc.first?.words == "Some text" && krc.first?.wordTimings?.map(\.startTimeMS) == [1000, 1300], "Kugou words count from the start of the line")
        check(KugouKrcDecoder.decryptToLRCLikeText(Data("nonsense".utf8)) == nil, "Kugou data in another format is refused")

        let yrc = NetEaseYrcParser.parseLyricLines(from: "{\"t\":0}\n[1000,900](1000,300,0)Some (1300,200,0)text")
        check(yrc.count == 1 && yrc[0].words == "Some text" && yrc[0].wordTimings?.map(\.startTimeMS) == [1000, 1300], "NetEase words count from the start of the song")

        let qrc = QQMusicQrcDecoder.parseLyricLines(from: "[ti:x]\n[1000,900]Some (1000,300)text(1300,200)")
        check(qrc.first?.words == "Some text" && qrc.first?.wordTimings?.map(\.startTimeMS) == [1000, 1300], "QQ Music words count from the start of the song")

        let plain = LyricsParser(lyrics: "[ar:x]\n[00:05.00]Later\n[00:01.00]First").lyrics
        check(starts(plain) == [1000, 5000] && plain.map(\.words) == ["First", "Later"], "plain lines come out in the order they are sung")

        let twice = "[00:05.00]Later\n[00:01.00][00:09.00] Chorus"
        for lines in [LyricsParser(lyrics: twice).lyrics, LRCLIBLyrics.decodeLyrics(input: twice)] {
            check(starts(lines) == [1000, 5000, 9000] && lines.map(\.words) == ["Chorus", "Later", "Chorus"], "a line with two times shows twice, without the times")
        }

        for (playing, offered, same) in [
            ("Porch Light - Remastered 2011", "Porch Light", true), ("Porch Light (feat. Someone)", "porch light", true),
            ("NAV - YOU FT. DON TOLIVER (OFFICIAL AUDIO)", "You", true), ("You", "Your Love", false),
            ("Kawaranai kara koso", "Kinou Karano Eshaku", false),
        ] { check(TextSimilarity.titlesMatch(playing, offered) == same, "\(playing) / \(offered)") }

        // The moving cover, from Apple's search, album page and playlists.
        let found = #"{"results":[{"collectionId":1,"collectionName":"Porch (Late Edition)","artistName":"The Folded Paper"},{"collectionId":2,"collectionName":"Porch","artistName":"The Folded Paper"},{"collectionId":3,"collectionName":"Porch","artistName":"Piano Covers"},{"collectionId":4,"collectionName":"Window","artistName":"The Folded Paper"},{"wrapperType":"x"}]}"#
        check(try MovingCover.albums(in: Data(found.utf8), like: Song(id: "", title: "", artist: "The Folded Paper", album: "Porch")) == [2, 1], "only the same album by the same artist, the exact name first")
        let list = URL(string: "https://mvod.itunes.apple.com/a/x_default.m3u8")!
        check(MovingCover.playlist(inPage: #""videoArtwork":{"dictionary":{"motionDetailSquare":{"video":"\#(list)"}}},"tallVideoArtwork":null"#) == list, "an album page names its moving cover")
        check(MovingCover.playlist(inPage: #""videoArtwork":null,"tallVideoArtwork":{"video":"\#(list)"}"#) == nil, "a still cover stays still")
        let streams = [(900, 960, "s"), (9000, 1080, "big"), (5000, 1080, "good"), (3000, 1080, "small")]
            .map { "#EXT-X-STREAM-INF:AVERAGE-BANDWIDTH=1,BANDWIDTH=\($0)000,RESOLUTION=\($1)x\($1)\n\($2).m3u8" }.joined(separator: "\n")
        check(MovingCover.stream(in: "#EXTM3U\n" + streams, at: list)?.absoluteString == "https://mvod.itunes.apple.com/a/good.m3u8", "sharp, but not a big download")
        check(MovingCover.video(in: "#EXT-X-MAP:URI=\"v-.mp4\",BYTERANGE=\"9@0\"", at: list)?.lastPathComponent == "v-.mp4", "the stream is one file")

        let album = "4yP0hdKOZPNshxUOjY0cZj"
        check(AlbumPage.albumID(inPage: #"<meta name="music:album" content="https://open.spotify.com/album/\#(album)"/>"#) == album, "a song's page names its album")
        let tracks = #"{"items":{"tracks":[{"name":"One","artists":[{"name":"A"}],"externalIds":{"spotify":["1234567890123456789012"]}},{"name":"One","artists":[{"name":"A"}],"externalIds":{"spotify":["2234567890123456789012"]}},{"name":"Other","artists":[],"externalIds":{"spotify":[]}}]}}"#
        let hits = SongCatalog.results("one", exact: try JSONDecoder().decode(StatsAnswer.self, from: Data(tracks.utf8))).list
        check(hits.context == nil && hits.songs.map(\.artist) == ["A"], "only distinct Spotify songs appear in search")
        let (id, film) = ({ (n: Int) in String(repeating: "\(n)", count: 22) }, "Harbour The Return")
        let apple = [AppleSong(trackName: "Sajana", artistName: "Ana & Bo", collectionName: "\(film) (Original Motion Picture Soundtrack)"), AppleSong(trackName: "Tide (From \"Harbour\")", artistName: "Ana", collectionName: "Tide - Single")]
        check(SongCatalog.moreNames(for: "Sajna Bo", hits: apple) == ["sajana", "tide", "harbour the return", "harbour"], "a misspelled song is looked up by its real name, and its album too")
        func answer(_ tracks: String, _ albums: String) throws -> StatsAnswer { try JSONDecoder().decode(StatsAnswer.self, from: Data(#"{"items":{"tracks":[\#(tracks)],"albums":[\#(albums)]}}"#.utf8)) }
        let wrong = try answer(#"{"name":"Sajna","artists":[{"name":"Cover Band"}],"externalIds":{"spotify":["\#(id(1))"]}}"#, #"{"name":"Sajna","type":"single","artists":[{"name":"Cover Band"}],"externalIds":{"spotify":["\#(id(2))"]}}"#)
        let right = try answer(#"{"name":"Sajana","artists":[{"name":"Other"}],"externalIds":{"spotify":["\#(id(3))"]}},{"name":"Sajana","artists":[{"name":"Bo"}],"albums":[{"name":"\#(film)"}],"externalIds":{"spotify":["\#(id(4))"]}}"#, #"{"name":"\#(film)","type":"album","artists":[{"name":"Bo"}],"externalIds":{"spotify":[]}}"#)
        let meant = SongCatalog.results("sajna", exact: wrong, hits: apple, more: [right])
        check(meant.list.songs.map(\.id) == [id(4), id(1)], "the song that was meant comes first, by its own artist")
        check(meant.albums.map(\.page) == [.ofSong(id(4))], "its album shows too, found through the song when it has no Spotify ID; singles don't")
        let shelf = [("Porch - Single", "Nobody"), ("Porch", "Small Band"), ("Porch", "Big Band")].enumerated().map { AppleAlbum(collectionId: $0, collectionName: $1.0, artistName: $1.1, artworkUrl100: nil) }
        func pick(_ query: String, _ known: String = "") throws -> Int? { AppleAlbum.pick(from: shelf, for: query, known: try answer("", known).albums)?.collectionId }
        func famous(_ id: String) -> String { #"{"name":"Porch","type":"album","spotifyPopularity":90,"artists":[{"name":"Big Band"}],"externalIds":{"spotify":[\#(id)]}}"# }
        check(try pick("porch") == 1 && pick("porch big band") == 2 && pick("porch light") == nil, "an album is found by its name, with or without its artist, and a single is not one")
        check(try pick("porch", famous("")) == 2 && pick("porch", famous("\"\(id(5))\"")) == nil, "the famous album of that name wins")
        let way = shelf[2].hit(in: try answer(#"{"name":"Swing","artists":[{"name":"Other"}],"albums":[{"name":"Porch"}],"externalIds":{"spotify":["\#(id(6))"]}},{"name":"Swing","artists":[{"name":"Big Band"}],"albums":[{"name":"PORCH"}],"externalIds":{"spotify":["\#(id(7))"]}}"#, ""))
        check(way?.page == .ofSong(id(7)) && SongCatalog.results("porch", exact: wrong, record: way).albums.map(\.title) == ["Porch"], "one of its songs leads to an album the search buries")
        check(Album(id: "p", title: "", songs: [], source: .playlist).context == "spotify:playlist:p", "a playlist keeps its playback context")
        let page = #"<script id="__NEXT_DATA__" type="application/json">{"props":{"pageProps":{"state":{"data":{"entity":{"id":"x","name":"Porch","trackList":[{"uri":"spotify:track:a","title":"One","duration":1000,"isPlayable":true},{"uri":"spotify:episode:b","title":"Talk","duration":1},{"uri":"spotify:track:c","title":"Two","duration":2000,"isPlayable":false}]}}}}}}</script>"#
        check(AlbumPage.album(inPage: page)?.songs.map(\.id) == ["a", "c"], "an album page lists its songs")
        let covered = page.replacing(#""name":"Porch","#, with: #""name":"Porch","visualIdentity":{"image":[{"url":"https://a/64","maxWidth":64},{"url":"https://a/640","maxWidth":640},{"url":"https://a/300","maxWidth":300}]},"#)
        check(AlbumPage.album(inPage: covered)?.cover?.lastPathComponent == "640" && AlbumPage.album(inPage: page)?.cover == nil, "the biggest cover is taken, and a page without one still opens")
        check(["https://open.spotify.com/playlist/x", "open.spotify.com/playlist/x", "spotify:playlist:x"].allSatisfy(SongCatalog.isLink) && !SongCatalog.isLink("Violet: live"), "a link is told from a song's name")
        check(AlbumPage.album(inPage: page.replacing(/"duration":\d+/, with: #""duration":1e30"#))?.songs.first?.durationMS == Album.longest, "an impossible length is cut, not a crash later")
        check(AlbumPage.album(inPage: "<html>changed</html>") == nil, "a page in another format is no album, not a crash")

        // Lyrics saved on people's Macs by 0.1 have to keep opening.
        let saved = #"[{"startTimeMS":1000,"words":"Hi","wordTimings":[{"text":"Hi","startTimeMS":1000,"durationMS":300}]},{"startTimeMS":2000,"words":"there"}]"#
        check(try JSONDecoder().decode([LyricLine].self, from: Data(saved.utf8)).count == 2, "saved lyrics still open")
        print("ok")
    }
}
