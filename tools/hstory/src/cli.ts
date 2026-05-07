#!/usr/bin/env node
import { existsSync, mkdirSync, readFileSync, readdirSync, statSync, writeFileSync } from "node:fs";
import { dirname, join, relative, resolve } from "node:path";

import { checkHStory, compileHStory, parseCsv, parseHStory, stringifyCsv } from "./index.js";

interface CliPaths {
  projectRoot: string;
  dialogueDir: string;
  i18nDir: string;
}

async function main(): Promise<void> {
  const args = process.argv.slice(2);
  const command = args.shift();
  if (!command || !["compile", "check"].includes(command)) {
    printUsageAndExit(1);
  }

  const workspaceIndex = args.indexOf("--workspace");
  if (workspaceIndex !== -1) {
    const projectRoot = resolve(args[workspaceIndex + 1] ?? ".");
    const files = findHStoryFiles(join(projectRoot, "story_src"));
    if (files.length === 0) {
      console.log("No .hstory files found.");
      return;
    }
    for (const file of files) {
      command === "compile" ? compileFile(file, makePaths(projectRoot)) : checkFile(file);
    }
    console.log(`${command === "compile" ? "compiled" : "checked"} ${files.length} files`);
    return;
  }

  const file = args[0];
  if (!file) printUsageAndExit(1);
  const absoluteFile = resolve(file);
  if (command === "compile") {
    const projectRoot = findProjectRoot(dirname(absoluteFile));
    compileFile(absoluteFile, makePaths(projectRoot));
  } else {
    checkFile(absoluteFile);
  }
}

function compileFile(file: string, paths: CliPaths): void {
  const source = readFileSync(file, "utf8");
  const sourcePath = toPortablePath(relative(paths.projectRoot, file));
  const parsed = parseHStory(source, sourcePath);
  const diagnostics = checkHStory(parsed);
  if (diagnostics.length > 0) {
    for (const diagnostic of diagnostics) {
      console.error(`${sourcePath}:${diagnostic.range.start.line + 1}:${diagnostic.range.start.character + 1} ${diagnostic.code}: ${diagnostic.message}`);
    }
    process.exitCode = 1;
    return;
  }

  const dialoguePath = join(paths.dialogueDir, `${parsed.story.name}.dialogue`);
  const csvPath = join(paths.i18nDir, `dialogue_${parsed.story.name}.csv`);
  const manifestPath = join(paths.i18nDir, `dialogue_${parsed.story.name}.manifest.json`);
  const previousCsv = existsSync(csvPath) ? parseCsv(readFileSync(csvPath, "utf8")) : undefined;
  const previousManifest = existsSync(manifestPath) ? JSON.parse(readFileSync(manifestPath, "utf8")) : undefined;

  const compiled = compileHStory(parsed, {
    sourcePath,
    previousCsv,
    previousManifest,
  });

  mkdirSync(dirname(dialoguePath), { recursive: true });
  mkdirSync(dirname(csvPath), { recursive: true });
  writeFileSync(dialoguePath, compiled.dialogue, "utf8");
  writeFileSync(csvPath, stringifyCsv(compiled.csv), "utf8");
  writeFileSync(manifestPath, `${JSON.stringify(compiled.manifest, null, 2)}\n`, "utf8");
  console.log(`compiled ${parsed.story.name}`);
  console.log(`  dialogue: ${toPortablePath(relative(paths.projectRoot, dialoguePath))}`);
  console.log(`  i18n: ${toPortablePath(relative(paths.projectRoot, csvPath))}`);
}

function checkFile(file: string): void {
  const source = readFileSync(file, "utf8");
  const parsed = parseHStory(source, toPortablePath(file));
  const diagnostics = checkHStory(parsed);
  for (const diagnostic of diagnostics) {
    console.error(`${file}:${diagnostic.range.start.line + 1}:${diagnostic.range.start.character + 1} ${diagnostic.code}: ${diagnostic.message}`);
  }
  if (diagnostics.length > 0) {
    process.exitCode = 1;
  } else {
    console.log(`checked ${file}`);
  }
}

function makePaths(projectRoot: string): CliPaths {
  return {
    projectRoot,
    dialogueDir: join(projectRoot, "addons", "dialogue_manager", "dialogue_file", "generated"),
    i18nDir: join(projectRoot, "assets", "i18n"),
  };
}

function findProjectRoot(start: string): string {
  let current = start;
  while (current !== dirname(current)) {
    if (existsSync(join(current, "project.godot"))) return current;
    current = dirname(current);
  }
  return start;
}

function findHStoryFiles(directory: string): string[] {
  if (!existsSync(directory)) return [];
  const entries = readdirSync(directory).map((entry) => join(directory, entry));
  return entries.flatMap((entry) => {
    if (statSync(entry).isDirectory()) return findHStoryFiles(entry);
    return entry.endsWith(".hstory") ? [entry] : [];
  });
}

function toPortablePath(path: string): string {
  return path.replace(/\\/g, "/");
}

function printUsageAndExit(code: number): never {
  console.error("Usage:");
  console.error("  hstory compile <file>");
  console.error("  hstory compile --workspace <project>");
  console.error("  hstory check <file>");
  process.exit(code);
}

void main();
