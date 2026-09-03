import fs from "node:fs/promises";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const scriptDir = path.dirname(fileURLToPath(import.meta.url));
const skillRoot = path.dirname(scriptDir);
const sdkEntry = path.join(skillRoot, "tools", "genai", "node_modules", "@google", "genai", "dist", "node", "index.mjs");
const progressIntervalMs = 15000;

function emitProgress(stage, state, message, stageStartedAt = Date.now()) {
  process.stderr.write(`[GVR_PROGRESS]${JSON.stringify({
    stage,
    state,
    message,
    elapsedSeconds: Math.round(((Date.now() - stageStartedAt) / 100)) / 10,
  })}\n`);
}

async function withProgress(stage, message, operation) {
  const stageStartedAt = Date.now();
  emitProgress(stage, "started", message, stageStartedAt);
  const heartbeat = setInterval(() => emitProgress(stage, "waiting", message, stageStartedAt), progressIntervalMs);
  try {
    const result = await operation();
    emitProgress(stage, "completed", message, stageStartedAt);
    return result;
  } catch (error) {
    emitProgress(stage, "failed", message, stageStartedAt);
    throw error;
  } finally {
    clearInterval(heartbeat);
  }
}

function fail(message, details = {}) {
  const error = new Error(message);
  Object.assign(error, details);
  throw error;
}

async function readJson(filePath, fallback) {
  try {
    return JSON.parse((await fs.readFile(filePath, "utf8")).replace(/^\uFEFF/, ""));
  } catch (error) {
    if (error.code === "ENOENT") return fallback;
    throw error;
  }
}

async function readUtf8(filePath) {
  return (await fs.readFile(filePath, "utf8")).replace(/^\uFEFF/, "");
}

async function writeJsonAtomic(filePath, value) {
  await fs.mkdir(path.dirname(filePath), { recursive: true });
  const temporaryPath = `${filePath}.${process.pid}.tmp`;
  await fs.writeFile(temporaryPath, JSON.stringify(value, null, 2), "utf8");
  await fs.rename(temporaryPath, filePath);
}

function videoMimeType(filePath) {
  const mimeTypes = {
    ".mp4": "video/mp4",
    ".mpeg": "video/mpeg",
    ".mpg": "video/mpg",
    ".mov": "video/mov",
    ".avi": "video/avi",
    ".webm": "video/webm",
    ".wmv": "video/wmv",
    ".3gp": "video/3gpp",
  };
  return mimeTypes[path.extname(filePath).toLowerCase()] ?? null;
}

function interactionText(interaction) {
  if (interaction.output_text) return interaction.output_text;
  const chunks = [];
  for (const step of interaction.steps ?? []) {
    if (step.type !== "model_output") continue;
    for (const content of step.content ?? []) {
      if (content.type === "text" && content.text) chunks.push(content.text);
    }
  }
  return chunks.join("");
}

async function waitForActiveFile(ai, file, pollSeconds) {
  return withProgress("video_processing", "Waiting for Gemini to process uploaded video.", async () => {
    let current = file;
    while (String(current.state ?? "").toUpperCase() === "PROCESSING") {
      await new Promise((resolve) => setTimeout(resolve, pollSeconds * 1000));
      current = await ai.files.get({ name: current.name });
    }
    const state = String(current.state ?? "").toUpperCase();
    if (state === "FAILED") fail(`Gemini Files API processing failed for ${current.name}.`);
    if (state && state !== "ACTIVE") fail(`Unexpected Gemini file state ${state} for ${current.name}.`);
    return current;
  });
}

async function ensureUploadedVideo(ai, filePath, cachePath, pollSeconds) {
  const absolutePath = path.resolve(filePath);
  const stat = await fs.stat(absolutePath);
  const key = `${absolutePath}|${stat.size}|${stat.mtimeMs}`;
  const cache = await readJson(cachePath, { schemaVersion: 1, entries: {} });
  let cached = cache.entries[key];
  if (cached?.name) {
    try {
      const remote = await withProgress("video_cache_lookup", "Checking cached Gemini video upload.", () => ai.files.get({ name: cached.name }));
      return await waitForActiveFile(ai, remote, pollSeconds);
    } catch (error) {
      const stale = error.status === 404 || /not found|processing failed/i.test(error.message);
      if (!stale) throw error;
      delete cache.entries[key];
      await writeJsonAtomic(cachePath, cache);
    }
  }

  const mimeType = videoMimeType(absolutePath);
  if (!mimeType) fail(`Unsupported video extension: ${path.extname(absolutePath)}`);
  const uploaded = await withProgress("video_upload", "Uploading analysis video to Gemini.", () => ai.files.upload({
    file: absolutePath,
    config: { mimeType, displayName: path.basename(absolutePath) },
  }));
  cache.entries[key] = {
    name: uploaded.name,
    uri: uploaded.uri,
    mimeType: uploaded.mimeType ?? mimeType,
    localPath: absolutePath,
  };
  await writeJsonAtomic(cachePath, cache);
  return await waitForActiveFile(ai, uploaded, pollSeconds);
}

async function cleanupFiles(ai, cachePath) {
  const cache = await readJson(cachePath, { entries: {} });
  const names = [...new Set(Object.values(cache.entries ?? {}).map((entry) => entry.name).filter(Boolean))];
  const errors = [];
  const stage = "remote_cleanup";
  const message = "Deleting uploaded Gemini video files.";
  const stageStartedAt = Date.now();
  emitProgress(stage, "started", message, stageStartedAt);
  const heartbeat = setInterval(() => emitProgress(stage, "waiting", message, stageStartedAt), progressIntervalMs);
  try {
    for (const name of names) {
      try {
        await ai.files.delete({ name });
      } catch (error) {
        errors.push({ name, message: error.message });
      }
    }
    if (errors.length) {
      emitProgress(stage, "failed", "One or more uploaded Gemini video files could not be deleted.", stageStartedAt);
    } else {
      emitProgress(stage, "completed", message, stageStartedAt);
    }
    await fs.rm(cachePath, { force: true });
    return { deleted: names.length - errors.length, errors };
  } finally {
    clearInterval(heartbeat);
  }
}

async function main() {
  const jobPath = process.argv[2];
  if (!jobPath) fail("A Gemini API job JSON path is required.");
  const job = await readJson(path.resolve(jobPath), null);
  if (!job) fail(`Gemini API job not found: ${jobPath}`);
  const apiKey = process.env.GEMINI_API_KEY;
  if (!apiKey) fail("GEMINI_API_KEY is missing from the child process environment.");

  const { GoogleGenAI } = await import(pathToFileURL(sdkEntry).href);
  const ai = new GoogleGenAI({ apiKey });
  if (job.action === "cleanup") {
    const result = await cleanupFiles(ai, path.resolve(job.uploadCachePath));
    process.stdout.write(JSON.stringify({ status: "cleaned", ...result }));
    return;
  }

  await withProgress("model_validation", "Validating configured Gemini model.", () => ai.models.get({ model: job.model }));
  const input = [{ type: "text", text: await readUtf8(path.resolve(job.promptPath)) }];
  for (const inputPath of job.inputPaths ?? []) {
    const absolutePath = path.resolve(inputPath);
    const mimeType = videoMimeType(absolutePath);
    if (mimeType) {
      const remote = await ensureUploadedVideo(ai, absolutePath, path.resolve(job.uploadCachePath), job.pollSeconds ?? 5);
      input.push({ type: "video", uri: remote.uri, mime_type: remote.mimeType ?? mimeType });
    } else {
      const text = await readUtf8(absolutePath);
      input.push({ type: "text", text: `# INCLUDED FILE: ${path.basename(absolutePath)}\n\n${text}` });
    }
  }

  const { interaction, response } = await withProgress("generation", "Waiting for Gemini analysis generation.", async () => {
    const interaction = await ai.interactions.create({
      model: job.model,
      input,
      store: false,
      generation_config: { thinking_level: job.thinking },
    });
    if (interaction.status && interaction.status !== "completed") {
      fail(`Gemini interaction ended with status ${interaction.status}.`, { details: interaction.errors });
    }
    const response = interactionText(interaction).trim();
    if (!response) fail("Gemini API returned an empty response.");
    return { interaction, response };
  });
  process.stdout.write(JSON.stringify({
    status: "completed",
    response,
    interactionId: interaction.id,
    model: job.model,
    usage: interaction.usage ?? null,
  }));
}

main().catch((error) => {
  const payload = {
    error: {
      name: error.name,
      message: error.message,
      status: error.status ?? null,
      code: error.code ?? null,
      details: error.details ?? null,
    },
  };
  process.stderr.write(JSON.stringify(payload));
  process.exitCode = 1;
});
