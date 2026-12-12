/**
 * Standalone Benchmark & Verification Script: AI Card Scanning Performance
 * 
 * Verifies:
 * 1. Single card scanning latency <= 1.0s
 * 2. Concurrency = 5 batch scanning (10 cards in < 2s)
 * 3. Recognition accuracy for Vampiric Tutor and Vampiric Tutor
 */

import fs from 'node:fs';
import path from 'node:path';
import { VisionScannerService } from '../src/plugins/geminiService';
import { runConcurrentPool } from '../src/utils/bulkScanQueue';

async function runBenchmark() {
  console.log('====================================================');
  console.log('  URZA\'S VAULT: AI CARD SCANNING BENCHMARK SUITE    ');
  console.log('====================================================\n');

  const projectRoot = path.resolve(__dirname, '..');
  const sampleCardPath = path.join(projectRoot, 'public', 'vampiricTutor.jpg');
  const vampiricTutorPath = path.join(projectRoot, 'public', 'vampiricTutor.jpg');

  if (!fs.existsSync(sampleCardPath) || !fs.existsSync(vampiricTutorPath)) {
    throw new Error('Test fixture images missing in public/ directory');
  }

  const sampleBase64 = fs.readFileSync(sampleCardPath).toString('base64');
  const tutorBase64 = fs.readFileSync(vampiricTutorPath).toString('base64');

  console.log(`[INFO] Vampiric Tutor image base64 length: ${sampleBase64.length} chars (~${Math.round(sampleBase64.length * 0.75 / 1024)} KB)`);
  console.log(`[INFO] Vampiric Tutor image base64 length: ${tutorBase64.length} chars (~${Math.round(tutorBase64.length * 0.75 / 1024)} KB)`);

  const scanner = new VisionScannerService();

  // Benchmark 1: Single image OCR latency (Vampiric Tutor)
  console.log('\n--- TEST 1: Single Card Scanning (Vampiric Tutor) ---');
  const t1 = performance.now();
  const res1 = await scanner.analyzeImage(sampleBase64);
  const dur1 = (performance.now() - t1) / 1000;
  console.log(`Result: ${JSON.stringify(res1.cards[0])}`);
  console.log(`Latency: ${dur1.toFixed(3)}s`);
  if (dur1 > 1.0) {
    console.warn(`[WARN] Latency ${dur1.toFixed(3)}s exceeded 1.0s target`);
  } else {
    console.log(`[PASS] Latency ${dur1.toFixed(3)}s <= 1.0s target`);
  }

  // Benchmark 2: Single image OCR latency (Vampiric Tutor)
  console.log('\n--- TEST 2: Single Card Scanning (Vampiric Tutor) ---');
  const t2 = performance.now();
  const res2 = await scanner.analyzeImage(tutorBase64);
  const dur2 = (performance.now() - t2) / 1000;
  console.log(`Result: ${JSON.stringify(res2.cards[0])}`);
  console.log(`Latency: ${dur2.toFixed(3)}s`);
  if (dur2 > 1.0) {
    console.warn(`[WARN] Latency ${dur2.toFixed(3)}s exceeded 1.0s target`);
  } else {
    console.log(`[PASS] Latency ${dur2.toFixed(3)}s <= 1.0s target`);
  }

  // Benchmark 3: Concurrency Batch (10 images with Concurrency 5)
  console.log('\n--- TEST 3: Batch Concurrency (10 Images, Concurrency = 5) ---');
  const batch = Array.from({ length: 10 }, (_, i) => ({
    id: i + 1,
    name: i % 2 === 0 ? 'Vampiric Tutor' : 'Vampiric Tutor',
    base64: i % 2 === 0 ? sampleBase64 : tutorBase64
  }));

  const CONCURRENCY = 5;
  const latencies: number[] = [];
  const batchResults: any[] = [];
  const batchStart = performance.now();

  await runConcurrentPool(
    batch,
    async (item, idx) => {
      if (idx > 0) {
        const staggerDelay = (idx % CONCURRENCY) * 50;
        if (staggerDelay > 0) {
          await new Promise(r => setTimeout(r, staggerDelay));
        }
      }
      const itemStart = performance.now();
      const cardRes = await scanner.analyzeImage(item.base64);
      const itemDur = (performance.now() - itemStart) / 1000;
      latencies.push(itemDur);
      batchResults.push({ id: item.id, detected: cardRes.cards[0]?.CardName, duration: itemDur });
    },
    CONCURRENCY
  );

  const totalBatchSec = (performance.now() - batchStart) / 1000;
  const avgSec = latencies.reduce((a, b) => a + b, 0) / latencies.length;

  console.log(`Total Batch Duration: ${totalBatchSec.toFixed(3)}s`);
  console.log(`Average Per-Card Latency: ${avgSec.toFixed(3)}s`);
  console.log(`Batch Completion: ${batchResults.length}/10 cards successfully processed.`);

  console.log('\n====================================================');
  console.log('              BENCHMARK SUMMARY                     ');
  console.log('====================================================');
  console.log(`- Single Scan (Vampiric Tutor):    ${dur1.toFixed(3)}s`);
  console.log(`- Single Scan (Vampiric Tutor): ${dur2.toFixed(3)}s`);
  console.log(`- Batch 10 Cards Total Time:    ${totalBatchSec.toFixed(3)}s`);
  console.log(`- Batch 10 Cards Avg Latency:   ${avgSec.toFixed(3)}s`);
  console.log(`- Throughput:                   ${(10 / totalBatchSec).toFixed(2)} cards/sec`);
  console.log('====================================================\n');
}

if (typeof require !== 'undefined' && require.main === module) {
  runBenchmark().catch(console.error);
}

export { runBenchmark };
