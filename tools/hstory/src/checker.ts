import type {
  ChoiceStatement,
  GotoStatement,
  HStoryDiagnostic,
  LineStatement,
  ParsedHStory,
  PopupStatement,
  Range,
  StatementNode,
} from "./ast.js";

export interface CheckOptions {
  speakers?: string[];
}

export function checkHStory(parsed: ParsedHStory, options: CheckOptions = {}): HStoryDiagnostic[] {
  const diagnostics: HStoryDiagnostic[] = [];
  const titles = new Map<string, Range>();
  const explicitIds = new Map<string, Range>();
  const knownSpeakers = new Set(options.speakers ?? ["observer", "chengxi", "澄息"]);

  for (const title of parsed.story.titles) {
    if (titles.has(title.name)) {
      diagnostics.push(error("duplicate_title", `Duplicate title "${title.name}".`, title.range));
    } else {
      titles.set(title.name, title.range);
    }
  }

  for (const title of parsed.story.titles) {
    walkStatements(title.body, (statement) => {
      if (statement.kind === "line") {
        checkLine(statement, knownSpeakers, explicitIds, diagnostics);
      } else if (statement.kind === "goto") {
        checkGoto(statement, titles, diagnostics);
      } else if (statement.kind === "choice") {
        checkChoice(statement, titles, diagnostics);
      } else if (statement.kind === "popup") {
        checkPopup(statement, diagnostics);
      }
    });
  }

  return diagnostics;
}

function checkLine(
  statement: LineStatement,
  knownSpeakers: Set<string>,
  explicitIds: Map<string, Range>,
  diagnostics: HStoryDiagnostic[],
): void {
  if (!knownSpeakers.has(statement.speaker)) {
    diagnostics.push(error("unknown_speaker", `Unknown speaker "${statement.speaker}".`, statement.range));
  }

  if (statement.explicitId) {
    if (explicitIds.has(statement.explicitId)) {
      diagnostics.push(error("duplicate_explicit_id", `Duplicate explicit text id "${statement.explicitId}".`, statement.range));
    } else {
      explicitIds.set(statement.explicitId, statement.range);
    }
  }
}

function checkGoto(statement: GotoStatement, titles: Map<string, Range>, diagnostics: HStoryDiagnostic[]): void {
  if (!titles.has(statement.target)) {
    diagnostics.push(error("missing_goto_target", `Missing goto target "${statement.target}".`, statement.range));
  }
}

function checkChoice(statement: ChoiceStatement, titles: Map<string, Range>, diagnostics: HStoryDiagnostic[]): void {
  for (const option of statement.options) {
    if (!titles.has(option.target)) {
      diagnostics.push(error("missing_goto_target", `Missing choice target "${option.target}".`, option.range));
    }
  }
}

function checkPopup(statement: PopupStatement, diagnostics: HStoryDiagnostic[]): void {
  if (!["confirm", "timed", "confirm_or_timed"].includes(statement.mode)) {
    diagnostics.push(error("popup_argument_error", `Unknown popup mode "${statement.mode}".`, statement.range));
    return;
  }

  if ((statement.mode === "timed" || statement.mode === "confirm_or_timed") && typeof statement.seconds !== "number") {
    diagnostics.push(error("popup_argument_error", "Timed popup requires a seconds argument.", statement.range));
  }

  if (!statement.title || !statement.text) {
    diagnostics.push(error("popup_argument_error", "Popup requires title and text strings.", statement.range));
  }
}

function walkStatements(statements: StatementNode[], visit: (statement: StatementNode) => void): void {
  for (const statement of statements) {
    visit(statement);
    if (statement.kind === "if") {
      walkStatements(statement.body, visit);
    }
  }
}

function error(code: string, message: string, range: Range): HStoryDiagnostic {
  return { code, message, range, severity: "error" };
}
