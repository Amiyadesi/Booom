import test from "node:test";
import assert from "node:assert/strict";

import { checkHStory, getDocumentSymbols, getGotoDefinition, getHover, getLspCompletions, parseHStory } from "../src/index.js";

test("checker reports duplicate titles, missing goto targets, unknown speakers, popup argument errors, and duplicate explicit ids", () => {
  const source = `story bad_story {
  title start {
    stranger "未知角色"
    goto missing_title
    popup center timed "缺少秒数" "文本"
    observer "一号" @shared_id
    chengxi "二号" @shared_id
    end
  }
  title start {
    observer "重复标题"
    end
  }
}`;

  const parsed = parseHStory(source, "story_src/bad_story.hstory");
  const diagnostics = checkHStory(parsed, { speakers: ["observer", "chengxi"] });
  const codes = diagnostics.map((diagnostic) => diagnostic.code).sort();

  assert.deepEqual(codes, [
    "duplicate_explicit_id",
    "duplicate_title",
    "missing_goto_target",
    "popup_argument_error",
    "unknown_speaker",
  ]);
});

test("lsp helpers provide completion, hover, definition, and document symbols", () => {
  const source = `story hstory_demo {
  title popup_demo {
    observer "弹窗演示开始。"
    goto next_title
    end
  }
  title next_title {
    observer "下一段。"
    end
  }
}`;

  const parsed = parseHStory(source, "story_src/hstory_demo.hstory");

  assert.ok(getLspCompletions(parsed, { line: 3, character: 9 }).items.some((item) => item.label === "next_title"));
  assert.ok(getLspCompletions(parsed, { line: 2, character: 4 }).items.some((item) => item.label === "toast"));
  assert.equal(getGotoDefinition(parsed, "next_title")?.range.start.line, 6);
  assert.match(getHover(parsed, { line: 2, character: 14 })?.contents ?? "", /hstory_demo\.popup_demo\.line_001/);
  assert.deepEqual(
    getDocumentSymbols(parsed).map((symbol) => symbol.name),
    ["hstory_demo", "popup_demo", "next_title"],
  );
});
