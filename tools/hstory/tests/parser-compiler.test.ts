import test from "node:test";
import assert from "node:assert/strict";

import { compileHStory, parseHStory } from "../src/index.js";

const demoSource = `story hstory_demo {
  title popup_demo {
    observer "弹窗演示开始。"
    popup center+0,-40@520x180 confirm "边界确认" "这个弹窗会阻塞对白，直到玩家确认。"
    toast 3.5 top_right+0,0@360x84 "右上角提示" "这个提示不会阻塞对白。"
    hint controls right+12,-32@420x56 "按 Q 暂停相机。"
    observer "提示显示时，对话仍然继续。"
    popup center+0,70@520x170 timed 4.0 "限时提示" "倒计时结束后对白继续。"
    end
  }
}`;

test("parser reads story titles, dialogue, popup, toast, and hint statements", () => {
  const parsed = parseHStory(demoSource, "story_src/hstory_demo.hstory");

  assert.equal(parsed.story.name, "hstory_demo");
  assert.equal(parsed.story.titles[0].name, "popup_demo");
  assert.deepEqual(
    parsed.story.titles[0].body.map((statement) => statement.kind),
    ["line", "popup", "toast", "hint", "line", "popup", "end"],
  );
});

test("compiler emits Dialogue Manager text plus stable CSV and manifest entries", () => {
  const compiled = compileHStory(demoSource, {
    sourcePath: "story_src/hstory_demo.hstory",
    previousManifest: undefined,
    previousCsv: undefined,
  });

  assert.match(compiled.dialogue, /~ popup_demo/);
  assert.match(compiled.dialogue, /observer: 弹窗演示开始。 \[ID:hstory_demo\.popup_demo\.line_001\]/);
  assert.match(compiled.dialogue, /do HStoryRuntime\.popup_confirm\("center\+0,-40@520x180", "hstory_demo\.popup_demo\.popup_001\.title", "hstory_demo\.popup_demo\.popup_001\.text"\)/);
  assert.match(compiled.dialogue, /do! HStoryRuntime\.toast\(3\.5, "hstory_demo\.popup_demo\.toast_001\.title", "hstory_demo\.popup_demo\.toast_001\.text", "top_right\+0,0@360x84"\)/);
  assert.match(compiled.dialogue, /do! HStoryRuntime\.hint\("controls", "hstory_demo\.popup_demo\.hint_001\.text", "show", "right\+12,-32@420x56"\)/);
  assert.match(compiled.dialogue, /=> END/);

  assert.equal(compiled.csv.rows[0].key, "hstory_demo.popup_demo.line_001");
  assert.equal(compiled.csv.rows[0].zh_CN, "弹窗演示开始。");
  assert.equal(compiled.csv.rows[0].en_US, "");
  assert.equal(compiled.csv.rows[0]._speaker, "observer");
  assert.equal(compiled.csv.rows[1].key, "hstory_demo.popup_demo.popup_001.title");
  assert.equal(compiled.csv.rows[1].zh_CN, "边界确认");
  assert.equal(compiled.csv.rows[2].key, "hstory_demo.popup_demo.popup_001.text");
  assert.equal(compiled.manifest.entries[0].key, "hstory_demo.popup_demo.line_001");
  assert.equal(compiled.manifest.entries[0].source, "story_src/hstory_demo.hstory:3");
});

test("hint layout specs are optional and keep the legacy text-first form", () => {
  const source = `story hint_demo {
  title start {
    hint controls center+0,-80@480x64 "自定义提示"
    hint legacy "旧语法提示"
    end
  }
}`;

  const parsed = parseHStory(source, "story_src/hint_demo.hstory");
  const custom = parsed.story.titles[0].body[0];
  const legacy = parsed.story.titles[0].body[1];

  assert.equal(custom.kind, "hint");
  if (custom.kind === "hint") {
    assert.equal(custom.layout, "center+0,-80@480x64");
  }
  assert.equal(legacy.kind, "hint");
  if (legacy.kind === "hint") {
    assert.equal(legacy.layout, "right");
  }

  const compiled = compileHStory(parsed, {
    sourcePath: "story_src/hint_demo.hstory",
  });

  assert.match(compiled.dialogue, /HStoryRuntime\.hint\("controls", "hint_demo\.start\.hint_001\.text", "show", "center\+0,-80@480x64"\)/);
  assert.match(compiled.dialogue, /HStoryRuntime\.hint\("legacy", "hint_demo\.start\.hint_002\.text", "show", "right"\)/);
});

test("compiler preserves existing translations when CSV rows are regenerated", () => {
  const compiled = compileHStory(demoSource, {
    sourcePath: "story_src/hstory_demo.hstory",
    previousManifest: undefined,
    previousCsv: {
      rows: [
        {
          key: "hstory_demo.popup_demo.line_001",
          zh_CN: "旧中文会被源文刷新",
          en_US: "The popup demo begins.",
          _speaker: "observer",
          _title: "popup_demo",
          _notes: "keep me",
          _source: "old.hstory:1",
        },
      ],
    },
  });

  assert.equal(compiled.csv.rows[0].zh_CN, "弹窗演示开始。");
  assert.equal(compiled.csv.rows[0].en_US, "The popup demo begins.");
  assert.equal(compiled.csv.rows[0]._notes, "keep me");
});

test("compiler supports raw, do, goto, choice, and simple if blocks", () => {
  const source = `story control_demo {
  title start {
    raw "# passthrough"
    do SaveSystem.mark_seen()
    do! HStoryRuntime.hide_hint("controls")
    if SaveSystem.has_flag("branch") {
      observer "条件分支"
    }
    choice {
      option "继续" goto next
    }
  }
  title next {
    observer "结束"
    goto start
  }
}`;

  const compiled = compileHStory(source, {
    sourcePath: "story_src/control_demo.hstory",
  });

  assert.match(compiled.dialogue, /# passthrough/);
  assert.match(compiled.dialogue, /do SaveSystem\.mark_seen\(\)/);
  assert.match(compiled.dialogue, /do! HStoryRuntime\.hide_hint\("controls"\)/);
  assert.match(compiled.dialogue, /if SaveSystem\.has_flag\("branch"\)/);
  assert.match(compiled.dialogue, /observer: 条件分支 \[ID:control_demo\.start\.line_001\]/);
  assert.match(compiled.dialogue, /- 继续 => next/);
  assert.match(compiled.dialogue, /=> start/);
});
