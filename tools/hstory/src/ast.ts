export interface Position {
  line: number;
  character: number;
  offset: number;
}

export interface Range {
  start: Position;
  end: Position;
}

export interface ParsedHStory {
  source: string;
  sourcePath: string;
  story: StoryNode;
}

export interface StoryNode {
  kind: "story";
  name: string;
  range: Range;
  titles: TitleNode[];
}

export interface TitleNode {
  kind: "title";
  name: string;
  range: Range;
  body: StatementNode[];
}

export type StatementNode =
  | LineStatement
  | PopupStatement
  | ToastStatement
  | HintStatement
  | HideHintStatement
  | GotoStatement
  | DoStatement
  | RawStatement
  | ChoiceStatement
  | IfStatement
  | EndStatement;

export interface BaseStatement {
  range: Range;
}

export interface LineStatement extends BaseStatement {
  kind: "line";
  speaker: string;
  text: string;
  explicitId?: string;
}

export type PopupMode = "confirm" | "timed" | "confirm_or_timed";

export interface PopupStatement extends BaseStatement {
  kind: "popup";
  position: string;
  mode: PopupMode | string;
  seconds?: number;
  title: string;
  text: string;
}

export interface ToastStatement extends BaseStatement {
  kind: "toast";
  seconds: number;
  layout: string;
  title: string;
  text: string;
}

export interface HintStatement extends BaseStatement {
  kind: "hint";
  channel: string;
  layout: string;
  text: string;
  mode: string;
}

export interface HideHintStatement extends BaseStatement {
  kind: "hide_hint";
  channel: string;
}

export interface GotoStatement extends BaseStatement {
  kind: "goto";
  target: string;
}

export interface DoStatement extends BaseStatement {
  kind: "do";
  expression: string;
  blocking: boolean;
}

export interface RawStatement extends BaseStatement {
  kind: "raw";
  text: string;
}

export interface ChoiceOption {
  text: string;
  target: string;
  range: Range;
}

export interface ChoiceStatement extends BaseStatement {
  kind: "choice";
  options: ChoiceOption[];
}

export interface IfStatement extends BaseStatement {
  kind: "if";
  condition: string;
  body: StatementNode[];
}

export interface EndStatement extends BaseStatement {
  kind: "end";
}

export interface HStoryDiagnostic {
  code: string;
  message: string;
  range: Range;
  severity: "error" | "warning";
}

export interface ManifestEntry {
  key: string;
  story: string;
  title: string;
  localIndex: number;
  speaker: string;
  text: string;
  source: string;
  explicit: boolean;
}

export interface HStoryManifest {
  version: 1;
  generatedAt: string;
  entries: ManifestEntry[];
}

export interface CsvRow {
  key: string;
  zh_CN: string;
  en_US: string;
  _speaker: string;
  _title: string;
  _notes: string;
  _source: string;
}

export interface HStoryCsv {
  rows: CsvRow[];
}

export interface CompileOptions {
  sourcePath: string;
  previousManifest?: HStoryManifest;
  previousCsv?: HStoryCsv;
}

export interface CompileResult {
  dialogue: string;
  csv: HStoryCsv;
  manifest: HStoryManifest;
}
