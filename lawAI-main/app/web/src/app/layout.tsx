import type { Metadata } from "next";
import { Inter } from "next/font/google";
import "./globals.css";
import {
  ClerkProvider,
  SignInButton,
  SignUpButton,
  Show,
  UserButton
} from '@clerk/nextjs'

import { ThemeProvider } from "@/components/ThemeProvider";

const inter = Inter({
  variable: "--font-inter",
  subsets: ["latin"],
});

export const metadata: Metadata = {
  title: "AI Personal Lawyer (India)",
  description: "A strict, zero-hallucination legal AI assistant for Indian Law.",
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <ClerkProvider>
      <html lang="en" suppressHydrationWarning>
        <body className={`${inter.variable} antialiased font-sans h-screen w-screen overflow-hidden bg-background text-foreground`} suppressHydrationWarning>
          <ThemeProvider
            attribute="class"
            defaultTheme="dark"
            enableSystem
            disableTransitionOnChange
          >
            <div className="absolute top-4 right-8 z-50">
            <Show when="signed-out">
              <div className="flex gap-4">
                <SignInButton mode="modal">
                  <button className="px-4 py-2 text-sm font-medium text-slate-300 hover:text-white transition-colors">Sign In</button>
                </SignInButton>
                <SignUpButton mode="modal" fallbackRedirectUrl="/onboarding">
                  <button className="px-4 py-2 text-sm font-medium bg-indigo-600 hover:bg-indigo-500 text-white rounded-lg transition-colors">Sign Up</button>
                </SignUpButton>
              </div>
            </Show>
          </div>
          {children}
          </ThemeProvider>
        </body>
      </html>
    </ClerkProvider>
  );
}
