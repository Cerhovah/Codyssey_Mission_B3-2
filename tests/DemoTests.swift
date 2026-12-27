import Foundation

@main
struct DemoTests {
    static func main() throws {
        var player = Playback()
        player.toggle(0)
        player.tick(2)
        player.toggle(2)
        player.tick(102)
        precondition(!player.playing && player.remaining == 3 && player.index == 0)
        player.toggle(102)
        player.tick(104.9)
        precondition(player.index == 0)
        player.tick(105)
        precondition(player.index == 1 && player.remaining == 5)
        player.toggle(106)
        player.jump(to: 5, now: 106)
        player.jump(to: 4, now: 107)
        player.tick(200)
        precondition(!player.playing && player.index == 4 && player.remaining == 5)
        player.jump(to: 0, now: 200)
        player.toggle(200)
        for index in Step.all.indices {
            precondition(player.index == index && player.playing)
            player.tick(200 + Double(index + 1) * 5)
        }
        precondition(player.finished && !player.playing && player.index == Step.all.count - 1)
        player.toggle(300)
        precondition(player.playing && player.index == 0 && player.remaining == 5)
        print("PASS  5초 전환 · 일시정지 · 이어보기 · 이동 · 종료 · 다시 보기")

        let expected = [
            ["미스테이징", "7/7줄", "마스킹 1건", "요청 시도 0회"],
            ["3/7줄", "4줄 제외", "요청 시도 0회"],
            ["Commit Message\n금액"], ["Commit Message\nfix: "],
            ["PR Title\nfix: ", "## Why", "## What", "## How to Test"],
            ["Commit Message", "PR Title", "PR Body", "요청 시도 1회"],
            ["ON | 파일 7", "OFF | 파일 12", "토큰 0", "OK"], ["Ran ", " tests in ", "OK"]
        ]
        precondition(expected.count == Step.all.count)
        for (i, step) in Step.all.enumerated() {
            let output = try step.run()
            precondition(expected[i].allSatisfy { output.contains($0) })
            precondition(!output.contains("help@example.invalid") && !output.contains("offline-demo"))
            print("PASS  \(i + 1)  \(step.title)  \(step.source)")
        }
    }
}
