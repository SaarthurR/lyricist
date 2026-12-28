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

        // Lyrics saved on people's Macs by 0.1 have to keep opening.
        let saved = #"[{"startTimeMS":1000,"words":"Hi","wordTimings":[{"text":"Hi","startTimeMS":1000,"durationMS":300}]},{"startTimeMS":2000,"words":"there"}]"#
        check(try JSONDecoder().decode([LyricLine].self, from: Data(saved.utf8)).count == 2, "saved lyrics still open")
        print("ok")
    }
}
