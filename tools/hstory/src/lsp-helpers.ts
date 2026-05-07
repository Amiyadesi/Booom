import type { LineStatement, ParsedHStory, Position, Range, StatementNode } from "./ast.js";
import { getLineKey } from "./compiler.js";

export interface CompletionList {
  items: Array<{ label: string; kind: string }>;
}

export interface Location {
  uri: string;
  range: Range;
}

export interface Hover {
  contents: string;
  range?: Range;
}

export interface SymbolInformation {
  name: string;
  kind: string;
  range: Range;
  children?: SymbolInformation[];
}

const COMMAND_COMPLETIONS = ["toast", "hint", "hide_hint", "popup", "goto", "choice", "do", "raw", "end"];

export function getLspCompletions(parsed: ParsedHStory, _position: PositionLike): CompletionList {
  return {
    items: [
      ...parsed.story.titles.map((title) => ({ label: title.name, kind: "title" })),
      ...COMMAND_COMPLETIONS.map((label) => ({ label, kind: "keyword" })),
    ],
  };
}

export function getGotoDefinition(parsed: ParsedHStory, titleName: string): Location | undefined {
  const title = parsed.story.titles.find((candidate) => candidate.name === titleName);
  if (!title) return undefined;
  return {
    uri: parsed.sourcePath,
    range: title.range,
  };
}

export function getHover(parsed: ParsedHStory, position: PositionLike): Hover | undefined {
  for (const title of parsed.story.titles) {
    let lineIndex = 0;
    for (const statement of title.body) {
      if (statement.kind === "line") {
        lineIndex += 1;
        if (contains(statement.range, position)) {
          const key = getLineKey(parsed.story.name, title.name, statement, lineIndex);
          return {
            contents: `translation key: ${key}\ncompile target: addons/dialogue_manager/dialogue_file/generated/${parsed.story.name}.dialogue`,
            range: statement.range,
          };
        }
      }
    }
  }
  return undefined;
}

export function getDocumentSymbols(parsed: ParsedHStory): SymbolInformation[] {
  return [
    {
      name: parsed.story.name,
      kind: "story",
      range: parsed.story.range,
    },
    ...parsed.story.titles.map((title) => ({
      name: title.name,
      kind: "title",
      range: title.range,
    })),
  ];
}

export function getWorkspaceSymbols(parsedFiles: ParsedHStory[]): SymbolInformation[] {
  return parsedFiles.flatMap(getDocumentSymbols);
}

function contains(range: Range, position: PositionLike): boolean {
  if (position.line < range.start.line || position.line > range.end.line) return false;
  if (position.line === range.start.line && position.character < range.start.character) return false;
  if (position.line === range.end.line && position.character > range.end.character) return false;
  return true;
}

interface PositionLike {
  line: number;
  character: number;
}

export function flattenStatements(statements: StatementNode[]): StatementNode[] {
  return statements.flatMap((statement) => (statement.kind === "if" ? [statement, ...flattenStatements(statement.body)] : [statement]));
}

export function getLineStatements(parsed: ParsedHStory): LineStatement[] {
  return parsed.story.titles.flatMap((title) =>
    flattenStatements(title.body).filter((statement): statement is LineStatement => statement.kind === "line"),
  );
}
