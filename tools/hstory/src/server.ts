#!/usr/bin/env node
import {
  CompletionItemKind,
  createConnection,
  DiagnosticSeverity,
  DidChangeConfigurationNotification,
  DocumentSymbol,
  InitializeParams,
  InitializeResult,
  ProposedFeatures,
  SymbolKind,
  TextDocumentSyncKind,
  TextDocumentPositionParams,
  TextDocuments,
} from "vscode-languageserver/node.js";
import { TextDocument } from "vscode-languageserver-textdocument";

import { checkHStory, getDocumentSymbols, getGotoDefinition, getHover, getLspCompletions, parseHStory } from "./index.js";

const connection = createConnection(ProposedFeatures.all);
const documents: TextDocuments<TextDocument> = new TextDocuments(TextDocument);

connection.onInitialize((_params: InitializeParams): InitializeResult => ({
  capabilities: {
    textDocumentSync: TextDocumentSyncKind.Incremental,
    completionProvider: { resolveProvider: false },
    definitionProvider: true,
    hoverProvider: true,
    documentSymbolProvider: true,
    workspaceSymbolProvider: true,
  },
}));

connection.onInitialized(() => {
  connection.client.register(DidChangeConfigurationNotification.type, undefined).catch(() => undefined);
});

documents.onDidOpen((event) => validateDocument(event.document));
documents.onDidChangeContent((event) => validateDocument(event.document));

connection.onCompletion((params: TextDocumentPositionParams) => {
  const parsed = parseDocument(params.textDocument.uri);
  if (!parsed) return [];
  return getLspCompletions(parsed, params.position).items.map((item) => ({
    label: item.label,
    kind: item.kind === "title" ? CompletionItemKind.Reference : CompletionItemKind.Keyword,
  }));
});

connection.onDefinition((params) => {
  const parsed = parseDocument(params.textDocument.uri);
  if (!parsed) return undefined;
  const word = getWordAt(documents.get(params.textDocument.uri)?.getText() ?? "", params.position.line, params.position.character);
  const definition = getGotoDefinition(parsed, word);
  if (!definition) return undefined;
  return {
    uri: params.textDocument.uri,
    range: toLspRange(definition.range),
  };
});

connection.onHover((params) => {
  const parsed = parseDocument(params.textDocument.uri);
  if (!parsed) return undefined;
  const hover = getHover(parsed, params.position);
  if (!hover) return undefined;
  return {
    contents: { kind: "markdown", value: hover.contents },
    range: hover.range ? toLspRange(hover.range) : undefined,
  };
});

connection.onDocumentSymbol((params) => {
  const parsed = parseDocument(params.textDocument.uri);
  if (!parsed) return [];
  return getDocumentSymbols(parsed).map<DocumentSymbol>((symbol) => ({
    name: symbol.name,
    kind: symbol.kind === "story" ? SymbolKind.Namespace : SymbolKind.Method,
    range: toLspRange(symbol.range),
    selectionRange: toLspRange(symbol.range),
  }));
});

connection.onWorkspaceSymbol((params) => {
  const query = params.query.toLowerCase();
  return documents
    .all()
    .flatMap((document) => {
      const parsed = parseDocument(document.uri);
      if (!parsed) return [];
      return getDocumentSymbols(parsed)
        .filter((symbol) => symbol.name.toLowerCase().includes(query))
        .map((symbol) => ({
          name: symbol.name,
          kind: symbol.kind === "story" ? SymbolKind.Namespace : SymbolKind.Method,
          location: {
            uri: document.uri,
            range: toLspRange(symbol.range),
          },
        }));
    });
});

documents.listen(connection);
connection.listen();

function validateDocument(document: TextDocument): void {
  try {
    const parsed = parseHStory(document.getText(), document.uri);
    const diagnostics = checkHStory(parsed).map((diagnostic) => ({
      severity: diagnostic.severity === "error" ? DiagnosticSeverity.Error : DiagnosticSeverity.Warning,
      range: toLspRange(diagnostic.range),
      message: diagnostic.message,
      code: diagnostic.code,
      source: "hstory",
    }));
    connection.sendDiagnostics({ uri: document.uri, diagnostics });
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    connection.sendDiagnostics({
      uri: document.uri,
      diagnostics: [
        {
          severity: DiagnosticSeverity.Error,
          range: {
            start: { line: 0, character: 0 },
            end: { line: 0, character: 1 },
          },
          message,
          source: "hstory",
        },
      ],
    });
  }
}

function parseDocument(uri: string) {
  const document = documents.get(uri);
  if (!document) return undefined;
  try {
    return parseHStory(document.getText(), uri);
  } catch {
    return undefined;
  }
}

function toLspRange(range: { start: { line: number; character: number }; end: { line: number; character: number } }) {
  return {
    start: { line: range.start.line, character: range.start.character },
    end: { line: range.end.line, character: range.end.character },
  };
}

function getWordAt(text: string, line: number, character: number): string {
  const sourceLine = text.split(/\r?\n/)[line] ?? "";
  let start = character;
  let end = character;
  while (start > 0 && /[A-Za-z0-9_]/.test(sourceLine[start - 1]!)) start -= 1;
  while (end < sourceLine.length && /[A-Za-z0-9_]/.test(sourceLine[end]!)) end += 1;
  return sourceLine.slice(start, end);
}
