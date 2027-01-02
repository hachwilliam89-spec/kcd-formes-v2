import { SITE, titre, description } from './referencement'
import GameControls from '@/components/game/GameControls'
import type { Metadata } from "next";
import { Grenze } from "next/font/google";
import localFont from "next/font/local";
import "./globals.css";
import "./kingdom.css";
import "./fortifications.css";
import "./battle.css";

// Deux familles : identité fantasy pour les titres, romaine calligraphiée pour la lecture.
// Alegreya est préparée par scripts/polices/preparer-alegreya.py et partagée avec le client Godot.
const alegreya = localFont({ src: "./fonts/Alegreya.woff2", variable: "--font-lecture", weight: "500 900" });
const grenze = Grenze({ weight: "800", variable: "--font-hero", subsets: ["latin"] });

// Aperçu des liens partagés (LinkedIn, Discord…) : l'image vient de
// app/opengraph-image.jpg et app/twitter-image.jpg, en URL absolue grâce à metadataBase.
export const metadata: Metadata = {
  metadataBase: new URL(SITE),
  robots: { googleBot: { "max-image-preview": "large" } },
  title: titre,
  description,
  openGraph: {
    type: "website",
    url: "/",
    siteName: "War Seasons",
    locale: "fr_FR",
    title: titre,
    description,
  },
  twitter: { card: "summary_large_image", title: titre, description },
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html
      lang="fr"
      translate="no"
      className={`notranslate ${alegreya.variable} ${grenze.variable} h-full antialiased`}
    >
      <body className="min-h-full flex flex-col">{children}<GameControls /></body>
    </html>
  );
}
