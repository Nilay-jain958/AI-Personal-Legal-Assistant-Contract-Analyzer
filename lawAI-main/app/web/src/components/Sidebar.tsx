"use client";

import { MessageSquare, Settings, Scale, Moon, Sun, MessageCircle, Database } from "lucide-react";
import { useTheme } from "next-themes";
import Link from "next/link";
import { useEffect, useState } from "react";
import { UserButton, useUser, useClerk } from "@clerk/nextjs";

type Conversation = {
  id: string;
  title: string;
  updated_at: string;
};

export function Sidebar({ 
  onNewChat,
  conversations = [],
  activeConvId = null,
  onSelectConv
}: { 
  onNewChat?: () => void;
  conversations?: Conversation[];
  activeConvId?: string | null;
  onSelectConv?: (id: string) => void;
}) {
  const { theme, setTheme } = useTheme();
  const [mounted, setMounted] = useState(false);
  const { user } = useUser();
  const { openUserProfile } = useClerk();

  // Prevent hydration mismatch
  useEffect(() => setMounted(true), []);

  return (
    <aside className="h-full bg-sidebar border-r border-sidebar-border w-64 flex flex-col shrink-0 z-40 overflow-hidden">
      
      {/* Top Logo Area */}
      <div className="h-16 w-full flex items-center px-5 shrink-0">
        <div className="w-8 h-8 rounded-lg bg-primary text-primary-foreground flex items-center justify-center shrink-0 shadow-sm shadow-primary/20">
          <Scale size={18} />
        </div>
        <span className="ml-3 font-bold text-lg text-sidebar-foreground whitespace-nowrap tracking-tight">
          Law AI
        </span>
      </div>

      {/* Navigation Actions */}
      <div className="px-3 mt-4 mb-2 shrink-0">
        {onNewChat && (
          <button 
            onClick={onNewChat}
            className="w-full flex items-center px-3 py-2.5 rounded-xl text-primary bg-primary/10 hover:bg-primary/20 transition-all font-medium text-sm shadow-sm"
          >
            <MessageSquare size={16} className="mr-2" />
            New Chat
          </button>
        )}
      </div>

      {/* Chat History Section */}
      <div className="flex-1 w-full flex flex-col overflow-y-auto px-3 py-2 space-y-1">
        <h3 className="text-[11px] font-semibold text-sidebar-foreground/50 uppercase tracking-wider px-2 mb-2 mt-2">
          Recent History
        </h3>
        
        {!onSelectConv ? (
          <p className="text-xs text-muted-foreground px-2 italic text-center mt-4">Return to Chat to view history.</p>
        ) : conversations.length === 0 ? (
          <p className="text-xs text-muted-foreground px-2 italic">No previous chats.</p>
        ) : (
          conversations.map(conv => (
            <button
              key={conv.id}
              onClick={() => onSelectConv(conv.id)}
              className={`w-full flex items-center text-left px-3 py-2 rounded-lg text-sm transition-colors group ${
                activeConvId === conv.id 
                  ? 'bg-sidebar-hover text-sidebar-foreground font-medium' 
                  : 'text-sidebar-foreground/70 hover:bg-sidebar-hover/50 hover:text-sidebar-foreground'
              }`}
            >
              <MessageCircle size={14} className={`mr-2 shrink-0 ${activeConvId === conv.id ? 'text-primary' : 'text-sidebar-foreground/40 group-hover:text-sidebar-foreground/60'}`} />
              <span className="truncate">{conv.title}</span>
            </button>
          ))
        )}
      </div>

      {/* Bottom Actions (Theme Toggle & User) */}
      <div className="w-full p-3 flex flex-col gap-1 border-t border-sidebar-border shrink-0">
        
        <Link 
          href="/admin"
          className="w-full flex items-center px-3 py-2.5 rounded-xl text-sidebar-foreground/70 hover:bg-sidebar-hover hover:text-sidebar-foreground transition-colors group"
        >
          <Database size={18} className="mr-3 group-hover:text-primary transition-colors" />
          <span className="font-medium text-sm">
            Admin Dashboard
          </span>
        </Link>

        {mounted && (
          <button
            onClick={() => setTheme(theme === 'dark' ? 'light' : 'dark')}
            className="w-full flex items-center px-3 py-2.5 rounded-xl text-sidebar-foreground/70 hover:bg-sidebar-hover hover:text-sidebar-foreground transition-colors"
          >
            {theme === 'dark' ? <Sun size={18} className="mr-3" /> : <Moon size={18} className="mr-3" />}
            <span className="font-medium text-sm">
              {theme === 'dark' ? 'Light Mode' : 'Dark Mode'}
            </span>
          </button>
        )}

        <button 
          onClick={() => openUserProfile()}
          className="w-full flex items-center px-3 py-2.5 rounded-xl text-sidebar-foreground/70 hover:bg-sidebar-hover hover:text-sidebar-foreground transition-colors"
        >
          <Settings size={18} className="mr-3" />
          <span className="font-medium text-sm">
            Settings
          </span>
        </button>

        <div className="w-full flex items-center px-3 py-2 mt-1 rounded-xl group hover:bg-sidebar-hover transition-colors">
          <div className="shrink-0 flex items-center justify-center cursor-pointer">
            <UserButton afterSignOutUrl="/" appearance={{ elements: { userButtonAvatarBox: "w-8 h-8" } }} />
          </div>
          <div 
            onClick={() => openUserProfile()}
            className="ml-3 flex flex-col overflow-hidden cursor-pointer flex-1"
          >
            <span className="text-sm font-semibold text-sidebar-foreground truncate group-hover:text-foreground transition-colors">
              {user?.firstName || "Guest"}
            </span>
            <span className="text-[11px] text-muted-foreground truncate">
              {user?.primaryEmailAddress?.emailAddress || "Sign in required"}
            </span>
          </div>
        </div>
      </div>
    </aside>
  );
}
