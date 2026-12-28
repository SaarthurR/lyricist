//
//  LyricsParser.swift
//  SpotlightLyrics
//
//  Created by Scott Rong on 2017/4/2.
//  Copyright © 2017 Scott Rong. All rights reserved.
//

import Foundation

public class LyricsParser {
    
    public var header: LyricsHeader
    var lyrics: [LyricLine] = []
    
    // MARK: Initializers
    
    public init(lyrics: String) {
        header = LyricsHeader()
        commonInit(lyrics: lyrics)
    }
    
    
    private func commonInit(lyrics: String) {
        header = LyricsHeader()
        parse(lyrics: lyrics)
    }
    
    
    // MARK: Privates
    
    private func parse(lyrics: String) {
        let lines = lyrics
            .replacingOccurrences(of: "\\n", with: "\n")
            .trimmingCharacters(in: .quotes)
            .trimmingCharacters(in: .newlines)
            .components(separatedBy: .newlines)
        
        for line in lines {
            parseLine(line: line)
        }
        
        // sort by time
        self.lyrics.sort{ $0.startTimeMS < $1.startTimeMS }
        
        // parse header into lyrics
        // insert header distribute by averge time intervals
////            if (headerLyrics.count > 0) {
////                headerLyrics.append(LyricsItem(time: intervalPerHeader * TimeInterval(headerLyrics.count), text: ""))
////            }
////            
////            self.lyrics.insert(contentsOf: headerLyrics, at: 0)
        
    }
    
    private func parseLine(line: String) {
        guard let line = line.blankToNil() else {
            return
        }

        if let offset = parseHeader(prefix: "offset", line: line) {
            header.offset = TimeInterval(offset) ?? 0
            return
        }
        if !line.hasSuffix("]") {
            lyrics += parseLyric(line: line)
        }
        
    }
    
    private func parseHeader(prefix: String, line: String) -> String? {
        if line.hasPrefix("[" + prefix + ":") && line.hasSuffix("]") {
            let startIndex = line.index(line.startIndex, offsetBy: prefix.count + 2)
            let endIndex = line.index(line.endIndex, offsetBy: -1)
            return String(line[startIndex..<endIndex])
        } else {
            return nil
        }
    }
    
    private func parseLyric(line: String) -> [LyricLine] {
        var cLine = line
        var items : [LyricLine] = []
        while(cLine.hasPrefix("[")) {
            guard let closureIndex = cLine.range(of: "]")?.lowerBound else {
                break
            }
            
            let startIndex = cLine.index(cLine.startIndex, offsetBy: 1)
            let endIndex = cLine.index(closureIndex, offsetBy: -1)
            let amidString = String(cLine[startIndex..<endIndex])
            
            let amidStrings = amidString.components(separatedBy: ":")
            var hour:TimeInterval = 0
            var minute: TimeInterval = 0
            var second: TimeInterval = 0
            if amidStrings.count >= 1 {
                second = TimeInterval(amidStrings[amidStrings.count - 1]) ?? 0
            }
            if amidStrings.count >= 2 {
                minute = TimeInterval(amidStrings[amidStrings.count - 2]) ?? 0
            }
            if amidStrings.count >= 3 {
                hour = TimeInterval(amidStrings[amidStrings.count - 3]) ?? 0
            }

            cLine.removeSubrange(cLine.startIndex..<cLine.index(closureIndex, offsetBy: 1))
            cLine = cLine.trimmingCharacters(in: .whitespaces)
                    // Create a LyricLine with the calculated start time and the remaining line as the words
            let lyricLine = LyricLine(startTime: 1000*(hour * 3600 + minute * 60 + second + header.offset), words: cLine)
            items.append(lyricLine)
        }
        

        return items
    }
}
