import type {
  ChoiceOption,
  ChoiceStatement,
  DoStatement,
  EndStatement,
  GotoStatement,
  HideHintStatement,
  HintStatement,
  IfStatement,
  LineStatement,
  ParsedHStory,
  PopupMode,
  PopupStatement,
  Position,
  Range,
  RawStatement,
  StatementNode,
  StoryNode,
  TitleNode,
  ToastStatement,
} from "./ast.js";

type TokenType = "identifier" | "string" | "number" | "symbol" | "eof";

interface Token {
  type: TokenType;
  value: string;
  range: Range;
}

export class HStoryParseError extends Error {
  constructor(
    message: string,
    readonly range: Range,
  ) {
    super(message);
  }
}

export function parseHStory(source: string, sourcePath = "<memory>"): ParsedHStory {
  const parser = new Parser(source, sourcePath);
  return parser.parse();
}

class Parser {
  private readonly tokens: Token[];
  private index = 0;

  constructor(
    private readonly source: string,
    private readonly sourcePath: string,
  ) {
    this.tokens = tokenize(source);
  }

  parse(): ParsedHStory {
    const storyKeyword = this.expectIdentifier("story");
    const storyName = this.expect("identifier", "Expected story name.").value;
    this.expectSymbol("{");

    const titles: TitleNode[] = [];
    while (!this.peekSymbol("}") && !this.peek("eof")) {
      titles.push(this.parseTitle());
    }

    const end = this.expectSymbol("}");
    const story: StoryNode = {
      kind: "story",
      name: storyName,
      titles,
      range: rangeFrom(storyKeyword.range.start, end.range.end),
    };
    return { source: this.source, sourcePath: this.sourcePath, story };
  }

  private parseTitle(): TitleNode {
    const titleKeyword = this.expectIdentifier("title");
    const titleName = this.expect("identifier", "Expected title name.").value;
    this.expectSymbol("{");

    const body = this.parseStatementsUntilBrace();
    const end = this.expectSymbol("}");
    return {
      kind: "title",
      name: titleName,
      body,
      range: rangeFrom(titleKeyword.range.start, end.range.end),
    };
  }

  private parseStatementsUntilBrace(): StatementNode[] {
    const statements: StatementNode[] = [];
    while (!this.peekSymbol("}") && !this.peek("eof")) {
      statements.push(this.parseStatement());
    }
    return statements;
  }

  private parseStatement(): StatementNode {
    const first = this.expect("identifier", "Expected statement.");

    switch (first.value) {
      case "end":
        return { kind: "end", range: first.range } satisfies EndStatement;
      case "popup":
        return this.parsePopup(first);
      case "toast":
        return this.parseToast(first);
      case "hint":
        return this.parseHint(first);
      case "hide_hint":
        return this.parseHideHint(first);
      case "goto":
        return this.parseGoto(first);
      case "do":
      case "do!":
        return this.parseDo(first);
      case "raw":
        return this.parseRaw(first);
      case "choice":
        return this.parseChoice(first);
      case "if":
        return this.parseIf(first);
      default:
        return this.parseSpeakerLine(first);
    }
  }

  private parsePopup(first: Token): PopupStatement {
    const position = this.parseLayoutSpecUntil(["confirm", "timed", "confirm_or_timed"], "Expected popup position.");
    const mode = this.expect("identifier", "Expected popup mode.").value as PopupMode | string;
    let seconds: number | undefined;
    if ((mode === "timed" || mode === "confirm_or_timed") && this.peek("number")) {
      seconds = Number(this.advance().value);
    }
    const title = this.peek("string") ? this.advance().value : "";
    const text = this.peek("string") ? this.advance().value : "";
    return {
      kind: "popup",
      position,
      mode,
      seconds,
      title,
      text,
      range: rangeFrom(first.range.start, this.previous().range.end),
    };
  }

  private parseToast(first: Token): ToastStatement {
    const seconds = Number(this.expect("number", "Expected toast duration.").value);
    const layout = this.peek("string")
      ? "top_right"
      : this.parseLayoutSpecUntilString("top_right");
    const title = this.expect("string", "Expected toast title.").value;
    const text = this.expect("string", "Expected toast text.").value;
    return { kind: "toast", seconds, layout, title, text, range: rangeFrom(first.range.start, this.previous().range.end) };
  }

  private parseHint(first: Token): HintStatement {
    const channel = this.expect("identifier", "Expected hint channel.").value;
    const layout = this.peek("string")
      ? "right"
      : this.parseLayoutSpecUntilString("right");
    const textToken = this.expect("string", "Expected hint text.");
    let mode = "show";
    if (this.peek("identifier") && this.current().range.start.line === textToken.range.end.line) {
      mode = this.advance().value;
    }
    return {
      kind: "hint",
      channel,
      layout,
      text: textToken.value,
      mode,
      range: rangeFrom(first.range.start, this.previous().range.end),
    };
  }

  private parseHideHint(first: Token): HideHintStatement {
    const channel = this.expect("identifier", "Expected hint channel.").value;
    return { kind: "hide_hint", channel, range: rangeFrom(first.range.start, this.previous().range.end) };
  }

  private parseGoto(first: Token): GotoStatement {
    const target = this.expect("identifier", "Expected goto target.").value;
    return { kind: "goto", target, range: rangeFrom(first.range.start, this.previous().range.end) };
  }

  private parseDo(first: Token): DoStatement {
    const start = this.current().range.start.offset;
    const end = findLineEnd(this.source, start);
    const expression = this.source.slice(start, end).trim();
    this.skipToOffset(end);
    return {
      kind: "do",
      expression,
      blocking: first.value === "do",
      range: rangeFrom(first.range.start, offsetToPosition(this.source, end)),
    };
  }

  private parseRaw(first: Token): RawStatement {
    let text = "";
    if (this.peek("string")) {
      text = this.advance().value;
    } else {
      const start = this.current().range.start.offset;
      const end = findLineEnd(this.source, start);
      text = this.source.slice(start, end).trim();
      this.skipToOffset(end);
    }
    return { kind: "raw", text, range: rangeFrom(first.range.start, this.previous().range.end) };
  }

  private parseChoice(first: Token): ChoiceStatement {
    const options: ChoiceOption[] = [];
    this.expectSymbol("{");
    while (!this.peekSymbol("}") && !this.peek("eof")) {
      const optionStart = this.expectIdentifier("option");
      const text = this.expect("string", "Expected choice text.").value;
      this.expectIdentifier("goto");
      const target = this.expect("identifier", "Expected choice target.").value;
      options.push({ text, target, range: rangeFrom(optionStart.range.start, this.previous().range.end) });
    }
    this.expectSymbol("}");
    return { kind: "choice", options, range: rangeFrom(first.range.start, this.previous().range.end) };
  }

  private parseIf(first: Token): IfStatement {
    const conditionStart = this.current().range.start.offset;
    while (!this.peekSymbol("{") && !this.peek("eof")) {
      this.advance();
    }
    const conditionEnd = this.current().range.start.offset;
    const condition = this.source.slice(conditionStart, conditionEnd).trim();
    this.expectSymbol("{");
    const body = this.parseStatementsUntilBrace();
    this.expectSymbol("}");
    return { kind: "if", condition, body, range: rangeFrom(first.range.start, this.previous().range.end) };
  }

  private parseLayoutSpecUntil(modeValues: string[], message: string): string {
    if (this.peek("string")) {
      return this.advance().value;
    }

    const startToken = this.current();
    if (startToken.type === "eof") {
      throw new HStoryParseError(message, startToken.range);
    }

    const start = startToken.range.start.offset;
    while (!this.peek("eof")) {
      const token = this.current();
      if (token.type === "identifier" && modeValues.includes(token.value)) {
        break;
      }
      this.advance();
    }

    const end = this.current().range.start.offset;
    const value = this.source.slice(start, end).trim();
    if (value === "") {
      throw new HStoryParseError(message, startToken.range);
    }
    return value;
  }

  private parseLayoutSpecUntilString(defaultValue: string): string {
    if (this.peek("string")) {
      return defaultValue;
    }

    const start = this.current().range.start.offset;
    while (!this.peek("eof") && !this.peek("string")) {
      this.advance();
    }
    const value = this.source.slice(start, this.current().range.start.offset).trim();
    return value === "" ? defaultValue : value;
  }

  private parseSpeakerLine(first: Token): LineStatement {
    const text = this.expect("string", "Expected dialogue text.").value;
    let explicitId: string | undefined;
    if (this.peekSymbol("@")) {
      this.advance();
      explicitId = this.expect("identifier", "Expected explicit translation id.").value;
    }
    return {
      kind: "line",
      speaker: first.value,
      text,
      explicitId,
      range: rangeFrom(first.range.start, this.previous().range.end),
    };
  }

  private expectIdentifier(value: string): Token {
    const token = this.expect("identifier", `Expected "${value}".`);
    if (token.value !== value) {
      throw new HStoryParseError(`Expected "${value}", got "${token.value}".`, token.range);
    }
    return token;
  }

  private expectSymbol(value: string): Token {
    const token = this.expect("symbol", `Expected "${value}".`);
    if (token.value !== value) {
      throw new HStoryParseError(`Expected "${value}", got "${token.value}".`, token.range);
    }
    return token;
  }

  private expect(type: TokenType, message: string): Token {
    const token = this.current();
    if (token.type !== type) {
      throw new HStoryParseError(message, token.range);
    }
    return this.advance();
  }

  private peek(type: TokenType): boolean {
    return this.current().type === type;
  }

  private peekSymbol(value: string): boolean {
    const token = this.current();
    return token.type === "symbol" && token.value === value;
  }

  private current(): Token {
    return this.tokens[this.index] ?? this.tokens[this.tokens.length - 1]!;
  }

  private previous(): Token {
    return this.tokens[Math.max(0, this.index - 1)]!;
  }

  private advance(): Token {
    const token = this.current();
    this.index += 1;
    return token;
  }

  private skipToOffset(offset: number): void {
    while (!this.peek("eof") && this.current().range.start.offset < offset) {
      this.advance();
    }
  }
}

function tokenize(source: string): Token[] {
  const tokens: Token[] = [];
  let offset = 0;
  let line = 0;
  let character = 0;

  const makePosition = (): Position => ({ line, character, offset });
  const advance = (count = 1): string => {
    let text = "";
    for (let i = 0; i < count; i += 1) {
      const char = source[offset] ?? "";
      text += char;
      offset += 1;
      if (char === "\n") {
        line += 1;
        character = 0;
      } else {
        character += 1;
      }
    }
    return text;
  };

  while (offset < source.length) {
    const char = source[offset]!;

    if (/\s/.test(char)) {
      advance();
      continue;
    }

    if (char === "#") {
      while (offset < source.length && source[offset] !== "\n") advance();
      continue;
    }

    const start = makePosition();

    if (char === '"') {
      advance();
      let value = "";
      while (offset < source.length && source[offset] !== '"') {
        if (source[offset] === "\\") {
          advance();
          const escaped = source[offset] ?? "";
          value += escaped === "n" ? "\n" : escaped;
          advance();
        } else {
          value += advance();
        }
      }
      if (source[offset] === '"') advance();
      tokens.push({ type: "string", value, range: rangeFrom(start, makePosition()) });
      continue;
    }

    if (/[0-9]/.test(char)) {
      let value = "";
      while (offset < source.length && /[0-9.]/.test(source[offset]!)) {
        value += advance();
      }
      tokens.push({ type: "number", value, range: rangeFrom(start, makePosition()) });
      continue;
    }

    if (/[A-Za-z_\u4e00-\u9fff]/.test(char)) {
      let value = "";
      while (offset < source.length && /[A-Za-z0-9_!\u4e00-\u9fff]/.test(source[offset]!)) {
        value += advance();
      }
      tokens.push({ type: "identifier", value, range: rangeFrom(start, makePosition()) });
      continue;
    }

    tokens.push({ type: "symbol", value: advance(), range: rangeFrom(start, makePosition()) });
  }

  const eof = makePosition();
  tokens.push({ type: "eof", value: "", range: rangeFrom(eof, eof) });
  return tokens;
}

function rangeFrom(start: Position, end: Position): Range {
  return { start, end };
}

function findLineEnd(source: string, start: number): number {
  const newline = source.indexOf("\n", start);
  return newline === -1 ? source.length : newline;
}

function offsetToPosition(source: string, targetOffset: number): Position {
  let line = 0;
  let character = 0;
  for (let offset = 0; offset < targetOffset; offset += 1) {
    if (source[offset] === "\n") {
      line += 1;
      character = 0;
    } else {
      character += 1;
    }
  }
  return { line, character, offset: targetOffset };
}
