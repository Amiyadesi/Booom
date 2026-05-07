import * as path from "node:path";
import { fileURLToPath } from "node:url";

import * as vscode from "vscode";
import { LanguageClient, LanguageClientOptions, ServerOptions, TransportKind } from "vscode-languageclient/node.js";

let client: LanguageClient | undefined;

export function activate(context: vscode.ExtensionContext): void {
  const serverModule = context.asAbsolutePath(path.join("dist", "src", "server.js"));
  const serverOptions: ServerOptions = {
    run: { module: serverModule, transport: TransportKind.ipc },
    debug: { module: serverModule, transport: TransportKind.ipc },
  };
  const clientOptions: LanguageClientOptions = {
    documentSelector: [{ scheme: "file", language: "hstory" }],
    synchronize: {
      fileEvents: vscode.workspace.createFileSystemWatcher("**/*.hstory"),
    },
  };

  client = new LanguageClient("hstory", "HStory Language Server", serverOptions, clientOptions);
  void client.start();
  context.subscriptions.push({ dispose: () => void client?.stop() });
  context.subscriptions.push(
    vscode.commands.registerCommand("hstory.compileCurrentFile", async () => {
      const activeFile = vscode.window.activeTextEditor?.document.uri.fsPath;
      if (!activeFile) {
        void vscode.window.showWarningMessage("HStory needs an active .hstory file.");
        return;
      }
      await runHStoryTask(["compile", activeFile]);
    }),
  );
  context.subscriptions.push(
    vscode.commands.registerCommand("hstory.compileWorkspace", async () => {
      const workspace = vscode.workspace.workspaceFolders?.[0]?.uri.fsPath;
      if (!workspace) {
        void vscode.window.showWarningMessage("HStory needs an open workspace.");
        return;
      }
      await runHStoryTask(["compile", "--workspace", workspace]);
    }),
  );
}

export function deactivate(): Thenable<void> | undefined {
  return client?.stop();
}

async function runHStoryTask(args: string[]): Promise<void> {
  const extensionRoot = vscode.extensions.getExtension("local.hstory-tools")?.extensionPath;
  const currentDir = path.dirname(fileURLToPath(import.meta.url));
  const cli = extensionRoot ? path.join(extensionRoot, "dist", "src", "cli.js") : path.join(currentDir, "cli.js");
  const task = new vscode.Task(
    { type: "hstory", args },
    vscode.TaskScope.Workspace,
    `HStory ${args[0]}`,
    "hstory",
    new vscode.ShellExecution(`node "${cli}" ${args.map((arg) => `"${arg}"`).join(" ")}`),
    [],
  );
  await vscode.tasks.executeTask(task);
}
