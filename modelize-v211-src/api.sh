#!/bin/sh
set -eu
mkdir -p $(dirname 'app/api/campaign/route.ts')
cat > 'app/api/campaign/route.ts' <<'__MODELIZE_API_0__'
export async function POST() {
  return Response.json(
    {
      error: "Endpoint monolítico desativado. Use /api/prepare e /api/shot: cada imagem/retry é processado isoladamente para evitar timeout e preservar a arquitetura Modelize.",
    },
    { status: 410 },
  );
}

__MODELIZE_API_0__
mkdir -p $(dirname 'app/api/prepare/route.ts')
cat > 'app/api/prepare/route.ts' <<'__MODELIZE_API_1__'
import { prepareCampaign } from "@/lib/pipeline";
import { CREATIVE_VARIANT_COUNT } from "@/lib/prompts";
import type { InlineImage } from "@/lib/types";

export const maxDuration = 300;

const MAX_FILE_BYTES = 6 * 1024 * 1024;
const MAX_TOTAL_BYTES = 14 * 1024 * 1024;
const MAX_MANUAL_CHARS = 1200;

async function toInline(file: File, label: string): Promise<InlineImage> {
  if (!file.type.startsWith("image/")) throw new Error(`${label}: formato inválido.`);
  if (file.size > MAX_FILE_BYTES) throw new Error(`${label}: máximo de 6 MB por imagem.`);
  return { data: Buffer.from(await file.arrayBuffer()).toString("base64"), mimeType: file.type || "image/jpeg", label };
}

export async function POST(request: Request) {
  const startedAt = Date.now();
  if (!process.env.GEMINI_API_KEY) return Response.json({ error: "GEMINI_API_KEY não configurada." }, { status: 503 });

  try {
    const form = await request.formData();
    const front = form.get("front");
    const back = form.get("back");
    const details = form.getAll("details");
    const videoFrames = form.getAll("videoFrames");
    const manualInstructionValue = form.get("manualInstruction");
    const manualInstruction = typeof manualInstructionValue === "string" ? manualInstructionValue.trim().slice(0, MAX_MANUAL_CHARS) : "";
    const creativeVariantValue = Number(form.get("creativeVariant"));
    const creativeVariant = Number.isFinite(creativeVariantValue)
      ? Math.max(0, Math.min(CREATIVE_VARIANT_COUNT - 1, Math.trunc(creativeVariantValue)))
      : 0;

    if (!(front instanceof File) || !front.size) return Response.json({ error: "Envie ao menos a referência frontal da peça." }, { status: 400 });
    const files = [front, ...(back instanceof File && back.size ? [back] : []), ...details, ...videoFrames].filter((item): item is File => item instanceof File && item.size > 0);
    if (files.reduce((total, file) => total + file.size, 0) > MAX_TOTAL_BYTES) return Response.json({ error: "Referências somadas excedem 14 MB." }, { status: 413 });

    const sources: InlineImage[] = [await toInline(front, "FRONT SOURCE — garment authority")];
    if (back instanceof File && back.size) sources.push(await toInline(back, "REAR SOURCE — garment authority"));
    for (const detail of details) if (detail instanceof File && detail.size) sources.push(await toInline(detail, "DETAIL SOURCE — garment authority"));
    const analysisSources = [...sources];
    for (const frame of videoFrames.slice(0, 4)) if (frame instanceof File && frame.size) analysisSources.push(await toInline(frame, "VIDEO ANALYSIS FRAME — supplementary garment evidence only"));

    console.log("[campaign:prepare] started", { sourceCount: sources.length, analysisCount: analysisSources.length, creativeVariant, hasManualInstruction: Boolean(manualInstruction) });
    const prepared = await prepareCampaign(analysisSources, back instanceof File && back.size > 0, creativeVariant, manualInstruction);
    console.log("[campaign:prepare] completed", { durationMs: Date.now() - startedAt, blockedManualRequests: prepared.manual.blockedRequests.length });
    return Response.json({ ...prepared, rearVerified: back instanceof File && back.size > 0 });
  } catch (error) {
    console.error("[campaign:prepare] failed", { durationMs: Date.now() - startedAt, error: error instanceof Error ? error.message : String(error) });
    return Response.json({ error: error instanceof Error ? error.message : "Falha ao preparar a campanha." }, { status: 500 });
  }
}

__MODELIZE_API_1__
mkdir -p $(dirname 'app/api/regenerate/route.ts')
cat > 'app/api/regenerate/route.ts' <<'__MODELIZE_API_2__'
export async function POST() {
  return Response.json(
    {
      error: "Endpoint de regeneração em lote desativado. Refaça a imagem pelo /api/shot, uma tentativa por requisição.",
    },
    { status: 410 },
  );
}

__MODELIZE_API_2__
mkdir -p $(dirname 'app/api/shot/route.ts')
cat > 'app/api/shot/route.ts' <<'__MODELIZE_API_3__'
import { generateShotAttempt } from "@/lib/pipeline";
import type { CreativePlan, GarmentDNA, InlineImage, ManualInstructionResolution, PipelineEvent, ShotKey, ShotResult } from "@/lib/types";

export const maxDuration = 300;

const MAX_FILE_BYTES = 6 * 1024 * 1024;
const MAX_TOTAL_BYTES = 20 * 1024 * 1024;
const SHOT_KEYS: ShotKey[] = ["master", "shot2", "shot3", "shot4", "shot5", "macro"];
const VALID_KEYS = new Set<ShotKey>(SHOT_KEYS);
const EMPTY_MANUAL: ManualInstructionResolution = {
  supplied: false, safeDirective: "", modelPreferences: [], scenePreferences: [], posePreferences: [],
  stylingPreferences: [], preservationEmphasis: [], blockedRequests: [],
};

async function toInline(file: File, label: string): Promise<InlineImage> {
  if (!file.type.startsWith("image/")) throw new Error(`${label}: formato inválido.`);
  if (file.size > MAX_FILE_BYTES) throw new Error(`${label}: máximo de 6 MB por imagem.`);
  return { data: Buffer.from(await file.arrayBuffer()).toString("base64"), mimeType: file.type || "image/jpeg", label };
}

export async function POST(request: Request) {
  const startedAt = Date.now();
  if (!process.env.GEMINI_API_KEY) return Response.json({ error: "GEMINI_API_KEY não configurada." }, { status: 503 });

  try {
    const form = await request.formData();
    const front = form.get("front");
    const back = form.get("back");
    const details = form.getAll("details");
    const videoFrames = form.getAll("videoFrames");
    const masterFile = form.get("master");
    const campaignHistoryFiles = form.getAll("campaignHistory");
    const keyValue = form.get("shotKey");
    const dnaValue = form.get("dna");
    const planValue = form.get("plan");
    const manualValue = form.get("manual");
    const previousFailuresValue = form.get("previousFailures");
    const attemptValue = Number(form.get("attempt"));

    if (!(front instanceof File) || !front.size) return Response.json({ error: "Referência frontal ausente." }, { status: 400 });
    if (typeof keyValue !== "string" || !VALID_KEYS.has(keyValue as ShotKey)) return Response.json({ error: "Imagem selecionada inválida." }, { status: 400 });
    if (typeof dnaValue !== "string" || typeof planValue !== "string") return Response.json({ error: "Contexto da produção ausente." }, { status: 400 });
    if (!Number.isInteger(attemptValue) || attemptValue < 1 || attemptValue > 6) return Response.json({ error: "Tentativa inválida." }, { status: 400 });

    const allFiles = [front, ...(back instanceof File && back.size ? [back] : []), ...details, ...videoFrames, ...campaignHistoryFiles, ...(masterFile instanceof File && masterFile.size ? [masterFile] : [])]
      .filter((item): item is File => item instanceof File && item.size > 0);
    if (allFiles.reduce((total, file) => total + file.size, 0) > MAX_TOTAL_BYTES) return Response.json({ error: "Referências somadas excedem 20 MB." }, { status: 413 });

    const dna = JSON.parse(dnaValue) as GarmentDNA;
    const plan = JSON.parse(planValue) as CreativePlan;
    const manual = typeof manualValue === "string" ? JSON.parse(manualValue) as ManualInstructionResolution : EMPTY_MANUAL;
    const previousFailures = typeof previousFailuresValue === "string"
      ? JSON.parse(previousFailuresValue) as Array<{ qc: ShotResult["qc"] }>
      : [];
    if (!Array.isArray(previousFailures)) return Response.json({ error: "Memória de QC inválida." }, { status: 400 });

    const sources: InlineImage[] = [await toInline(front, "FRONT SOURCE — garment authority")];
    if (back instanceof File && back.size) sources.push(await toInline(back, "REAR SOURCE — garment authority"));
    for (const detail of details) if (detail instanceof File && detail.size) sources.push(await toInline(detail, "DETAIL SOURCE — garment authority"));
    const analysisSources = [...sources];
    for (const frame of videoFrames.slice(0, 4)) if (frame instanceof File && frame.size) analysisSources.push(await toInline(frame, "VIDEO ANALYSIS FRAME — supplementary garment evidence only"));
    const master = masterFile instanceof File && masterFile.size
      ? await toInline(masterFile, "APPROVED MASTER — identity/studio/style authority")
      : null;
    const campaignHistory: InlineImage[] = [];
    for (let index = 0; index < campaignHistoryFiles.length; index++) {
      const item = campaignHistoryFiles[index];
      if (item instanceof File && item.size) campaignHistory.push(await toInline(item, `PRIOR APPROVED CAMPAIGN SHOT ${index + 1} — QC diversity comparison only`));
    }

    const key = keyValue as ShotKey;
    if (key !== "master" && key !== "macro" && !master) return Response.json({ error: "Master aprovada ausente para pose secundária." }, { status: 400 });
    const max = 6;
    if (attemptValue > max) return Response.json({ error: "Tentativa excede o limite desta imagem." }, { status: 400 });
    console.log("[campaign:shot] started", { key, attempt: attemptValue, previousFailures: previousFailures.length });

    const encoder = new TextEncoder();
    const stream = new ReadableStream({
      start(controller) {
        const emit = (event: PipelineEvent) => controller.enqueue(encoder.encode(`data: ${JSON.stringify(event)}\n\n`));
        const shotNumber = SHOT_KEYS.indexOf(key) + 1;
        emit({ type: "attempt", shot: key, attempt: attemptValue, max, message: key === "master" ? "Gerando imagem Master" : key === "macro" ? "Gerando macro do tecido" : `Gerando imagem ${String(shotNumber).padStart(2, "0")}` });
        void generateShotAttempt(sources, analysisSources, dna, plan, manual, key, master, attemptValue, previousFailures, campaignHistory)
          .then((shot) => {
            console.log("[campaign:shot] completed", { key, attempt: attemptValue, passed: shot.passed, durationMs: Date.now() - startedAt });
            emit({ type: "shot", shot });
          })
          .catch((error: unknown) => {
            const message = error instanceof Error ? error.message : "Falha ao gerar a imagem.";
            console.error("[campaign:shot] failed", { key, attempt: attemptValue, durationMs: Date.now() - startedAt, message });
            emit({ type: "error", message });
          })
          .finally(() => controller.close());
      },
    });

    return new Response(stream, {
      headers: {
        "Content-Type": "text/event-stream; charset=utf-8",
        "Cache-Control": "no-cache, no-transform",
        Connection: "keep-alive",
      },
    });
  } catch (error) {
    return Response.json({ error: error instanceof Error ? error.message : "Falha ao preparar geração." }, { status: 400 });
  }
}

__MODELIZE_API_3__
mkdir -p $(dirname 'app/api/status/route.ts')
cat > 'app/api/status/route.ts' <<'__MODELIZE_API_4__'
import { engineStatus } from "@/lib/gemini";

export async function GET() {
  return Response.json(engineStatus(), { headers: { "Cache-Control": "no-store" } });
}

__MODELIZE_API_4__
mkdir -p $(dirname 'next.config.ts')
cat > 'next.config.ts' <<'__MODELIZE_API_5__'
import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  experimental: {
    serverActions: {
      bodySizeLimit: "20mb",
    },
  },
};

export default nextConfig;

__MODELIZE_API_5__
mkdir -p $(dirname 'next-env.d.ts')
cat > 'next-env.d.ts' <<'__MODELIZE_API_6__'
/// <reference types="next" />
/// <reference types="next/image-types/global" />
import "./.next/types/routes.d.ts";
import "./.next/types/root-params.d.ts";

// NOTE: This file should not be edited
// see https://nextjs.org/docs/app/api-reference/config/typescript for more information.

__MODELIZE_API_6__
mkdir -p $(dirname 'tsconfig.json')
cat > 'tsconfig.json' <<'__MODELIZE_API_7__'
{
  "compilerOptions": {
    "target": "ES2022",
    "lib": [
      "dom",
      "dom.iterable",
      "esnext"
    ],
    "allowJs": false,
    "skipLibCheck": true,
    "strict": true,
    "noEmit": true,
    "esModuleInterop": true,
    "module": "esnext",
    "moduleResolution": "bundler",
    "resolveJsonModule": true,
    "isolatedModules": true,
    "jsx": "react-jsx",
    "incremental": true,
    "plugins": [
      {
        "name": "next"
      }
    ],
    "paths": {
      "@/*": [
        "./*"
      ]
    }
  },
  "include": [
    "next-env.d.ts",
    "**/*.ts",
    "**/*.tsx",
    ".next/types/**/*.ts",
    ".next/dev/types/**/*.ts"
  ],
  "exclude": [
    "node_modules"
  ]
}

__MODELIZE_API_7__
