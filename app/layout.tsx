import type { Metadata, Viewport } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "교주 타이쿤 — 구원은 유료입니다",
  description: "빚 3억의 사기꾼이 가짜 교단을 세워 같은 서버의 교주들과 신도·돈·영향력을 다투는 블랙코미디 경영 풍자 웹게임. 모든 단체·인물·지명은 가상입니다.",
};

export const viewport: Viewport = { width: "device-width", initialScale: 1, themeColor: "#d6136b" };

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="ko">
      <head>
        <link rel="preconnect" href="https://fonts.googleapis.com" />
        <link rel="preconnect" href="https://fonts.gstatic.com" crossOrigin="" />
        {/* eslint-disable-next-line @next/next/no-page-custom-font */}
        <link href="https://fonts.googleapis.com/css2?family=Black+Han+Sans&family=Nanum+Myeongjo:wght@800&family=Noto+Sans+KR:wght@400;700;900&display=swap" rel="stylesheet" />
      </head>
      <body>{children}</body>
    </html>
  );
}
