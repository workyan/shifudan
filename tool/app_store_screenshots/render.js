import fs from 'node:fs/promises';
import path from 'node:path';
import sharp from 'sharp';

const canvas = { width: 1320, height: 2868 };
const rootDir = path.resolve(path.dirname(new URL(import.meta.url).pathname), '..', '..');
const rawDir = path.join(rootDir, 'metadata', 'ios', 'screenshots', 'raw', 'zh-Hans');
const outputDir = path.join(rootDir, 'metadata', 'ios', 'screenshots', 'final', 'zh-Hans');
const exportRootDir = path.join(rootDir, 'metadata', 'ios', 'screenshots', 'app-store', 'zh-Hans');
const iconPath = path.join(rootDir, 'assets', 'branding', 'app_icon_master_ios.png');
const fontFamily = "'Hiragino Sans GB', 'PingFang SC', 'SF Pro Display', sans-serif";
const iphoneSizes = [
  { id: '6.9', width: 1320, height: 2868 },
  { id: '6.5', width: 1284, height: 2778 },
  { id: '6.3', width: 1206, height: 2622 },
  { id: '6.1', width: 1125, height: 2436 }
];

const slides = [
  {
    input: '01-dashboard.png',
    output: '01-leads-in-order.png',
    label: '首页总览',
    title: ['接单不乱'],
    subtitle: ['今天待办、待收尾款、返修跟进，', '一打开就清楚。'],
    theme: {
      bgStart: '#F7F1E8',
      bgEnd: '#E9D7C3',
      blobA: '#F2C79E',
      blobB: '#C86C2D',
      accent: '#C86C2D'
    }
  },
  {
    input: '02-quotes.png',
    output: '02-fast-quotes.png',
    label: '报价模板',
    title: ['30 秒生成', '报价单'],
    subtitle: ['常用项目和价格先定好，', '现场改价也不乱。'],
    theme: {
      bgStart: '#F3EFE7',
      bgEnd: '#DDE8EF',
      blobA: '#A9C5D6',
      blobB: '#4D7C93',
      accent: '#4D7C93'
    }
  },
  {
    input: '03-workorders.png',
    output: '03-balance-at-a-glance.png',
    label: '工单排期',
    title: ['尾款待收', '一眼看清'],
    subtitle: ['报价、上门、尾款、返修，', '都在一条线上。'],
    theme: {
      bgStart: '#F7F1E8',
      bgEnd: '#F2E3D4',
      blobA: '#F0BE96',
      blobB: '#D97734',
      accent: '#D97734'
    }
  },
  {
    input: '04-photo-detail.png',
    output: '04-photos-and-notes.png',
    label: '现场记录',
    title: ['完工照片', '统一归档'],
    subtitle: ['备注和现场图片收在同一笔工单里，', '售后更好回看。'],
    theme: {
      bgStart: '#F5EEE5',
      bgEnd: '#E7D8CB',
      blobA: '#E9B18E',
      blobB: '#A8663D',
      accent: '#A8663D'
    }
  },
  {
    input: '05-repair-history.png',
    output: '05-repairs-trackable.png',
    label: '返修跟进',
    title: ['返修记录', '可追踪'],
    subtitle: ['保修、回访和处理结果都有迹可循，', '不靠脑子记。'],
    theme: {
      bgStart: '#F6F0EA',
      bgEnd: '#E8D9D4',
      blobA: '#E7B6AE',
      blobB: '#C86F63',
      accent: '#C86F63'
    }
  }
];

function escapeXml(value) {
  return value
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&apos;');
}

function backgroundSvg(theme) {
  return `
  <svg width="${canvas.width}" height="${canvas.height}" viewBox="0 0 ${canvas.width} ${canvas.height}" xmlns="http://www.w3.org/2000/svg">
    <defs>
      <linearGradient id="bg" x1="0%" y1="0%" x2="100%" y2="100%">
        <stop offset="0%" stop-color="${theme.bgStart}"/>
        <stop offset="100%" stop-color="${theme.bgEnd}"/>
      </linearGradient>
      <radialGradient id="blobA" cx="50%" cy="50%" r="50%">
        <stop offset="0%" stop-color="${theme.blobA}" stop-opacity="0.55"/>
        <stop offset="100%" stop-color="${theme.blobA}" stop-opacity="0"/>
      </radialGradient>
      <radialGradient id="blobB" cx="50%" cy="50%" r="50%">
        <stop offset="0%" stop-color="${theme.blobB}" stop-opacity="0.22"/>
        <stop offset="100%" stop-color="${theme.blobB}" stop-opacity="0"/>
      </radialGradient>
    </defs>
    <rect width="100%" height="100%" fill="url(#bg)"/>
    <circle cx="1060" cy="360" r="300" fill="url(#blobA)"/>
    <circle cx="190" cy="2440" r="380" fill="url(#blobB)"/>
    <circle cx="1180" cy="2240" r="220" fill="url(#blobB)"/>
    <path d="M1080 0C1220 140 1310 300 1320 520V0H1080Z" fill="${theme.blobB}" opacity="0.18"/>
  </svg>
  `;
}

function textSvg(slide) {
  const titleLines = slide.title
    .map((line, index) => {
      const dy = index === 0 ? 0 : 168;
      return `<tspan x="96" dy="${dy}">${escapeXml(line)}</tspan>`;
    })
    .join('');

  const subtitleLines = slide.subtitle
    .map((line, index) => {
      const dy = index === 0 ? 0 : 68;
      return `<tspan x="96" dy="${dy}">${escapeXml(line)}</tspan>`;
    })
    .join('');

  return `
  <svg width="${canvas.width}" height="${canvas.height}" viewBox="0 0 ${canvas.width} ${canvas.height}" xmlns="http://www.w3.org/2000/svg">
    <style>
      .label {
        font-family: ${fontFamily};
        font-size: 34px;
        font-weight: 700;
        letter-spacing: 4px;
        fill: ${slide.theme.accent};
      }
      .title {
        font-family: ${fontFamily};
        font-size: 142px;
        font-weight: 800;
        fill: #1F1B17;
      }
      .subtitle {
        font-family: ${fontFamily};
        font-size: 48px;
        font-weight: 500;
        fill: rgba(31, 27, 23, 0.72);
      }
      .brand {
        font-family: ${fontFamily};
        font-size: 32px;
        font-weight: 700;
        fill: rgba(31, 27, 23, 0.6);
      }
    </style>
    <text class="brand" x="96" y="126">师傅单</text>
    <rect x="96" y="162" rx="28" ry="28" width="184" height="58" fill="${slide.theme.accent}" opacity="0.12"/>
    <text class="label" x="126" y="202">${escapeXml(slide.label)}</text>
    <text class="title" x="96" y="408">${titleLines}</text>
    <text class="subtitle" x="96" y="676">${subtitleLines}</text>
  </svg>
  `;
}

function iconPlateSvg(theme) {
  return `
  <svg width="180" height="180" viewBox="0 0 180 180" xmlns="http://www.w3.org/2000/svg">
    <defs>
      <filter id="shadow" x="-30%" y="-30%" width="160%" height="160%">
        <feDropShadow dx="0" dy="18" stdDeviation="14" flood-color="${theme.accent}" flood-opacity="0.22"/>
      </filter>
    </defs>
    <rect x="16" y="16" width="148" height="148" rx="42" fill="white" opacity="0.92" filter="url(#shadow)"/>
  </svg>
  `;
}

function shadowSvg(width, height) {
  return `
  <svg width="${width}" height="${height}" viewBox="0 0 ${width} ${height}" xmlns="http://www.w3.org/2000/svg">
    <defs>
      <filter id="blur" x="-30%" y="-30%" width="160%" height="160%">
        <feGaussianBlur stdDeviation="38"/>
      </filter>
    </defs>
    <ellipse cx="${width / 2}" cy="${height / 2}" rx="${width / 2 - 10}" ry="${height / 2 - 18}" fill="#4F2B14" opacity="0.22" filter="url(#blur)"/>
  </svg>
  `;
}

async function renderScreenCard(rawPath, width) {
  const metadata = await sharp(rawPath).metadata();
  const height = Math.round((metadata.height / metadata.width) * width);
  const roundedMask = Buffer.from(`
    <svg width="${width}" height="${height}" viewBox="0 0 ${width} ${height}" xmlns="http://www.w3.org/2000/svg">
      <rect width="${width}" height="${height}" rx="92" ry="92" fill="white"/>
    </svg>
  `);

  return sharp(rawPath)
    .resize(width)
    .composite([{ input: roundedMask, blend: 'dest-in' }])
    .png()
    .toBuffer();
}

async function ensureOutputDir() {
  await fs.mkdir(outputDir, { recursive: true });
  await Promise.all(
    iphoneSizes.map((size) =>
      fs.mkdir(path.join(exportRootDir, size.id), { recursive: true })
    )
  );
}

async function exportVariants(masterPath, filename) {
  await Promise.all(
    iphoneSizes.map((size) =>
      sharp(masterPath)
        .resize(size.width, size.height)
        .png()
        .toFile(path.join(exportRootDir, size.id, filename))
    )
  );
}

async function renderSlide(slide, iconBuffer) {
  const phoneWidth = 920;
  const phoneBuffer = await renderScreenCard(path.join(rawDir, slide.input), phoneWidth);
  const phoneLeft = 200;
  const phoneTop = 860;
  const phoneHeight = Math.round((2868 / 1320) * phoneWidth);

  const canvasBase = sharp({
    create: {
      width: canvas.width,
      height: canvas.height,
      channels: 4,
      background: { r: 0, g: 0, b: 0, alpha: 1 }
    }
  });

  const background = Buffer.from(backgroundSvg(slide.theme));
  const text = Buffer.from(textSvg(slide));
  const iconPlate = Buffer.from(iconPlateSvg(slide.theme));
  const shadow = Buffer.from(shadowSvg(880, 170));

  const iconSized = await sharp(iconBuffer).resize(120, 120).png().toBuffer();

  const masterPath = path.join(outputDir, slide.output);

  await canvasBase
    .composite([
      { input: background, left: 0, top: 0 },
      { input: shadow, left: 280, top: 2580 },
      { input: text, left: 0, top: 0 },
      { input: iconPlate, left: 1024, top: 108 },
      { input: iconSized, left: 1054, top: 138 },
      { input: phoneBuffer, left: phoneLeft, top: phoneTop }
    ])
    .png()
    .toFile(masterPath);

  await exportVariants(masterPath, slide.output);

  console.log(`Rendered ${slide.output} (${phoneHeight}px phone)`);
}

async function main() {
  await ensureOutputDir();
  const iconBuffer = await fs.readFile(iconPath);

  for (const slide of slides) {
    await renderSlide(slide, iconBuffer);
  }
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
