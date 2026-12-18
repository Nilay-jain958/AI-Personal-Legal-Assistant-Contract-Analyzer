"use client";

import { useState, useRef, useEffect } from "react";
import { useUser } from "@clerk/nextjs";
import { supabase } from "@/lib/supabaseClient";
import { useRouter } from "next/navigation";
import { Sidebar } from "@/components/Sidebar";
import { Paperclip, Mic, Sparkles, SendHorizontal, ArrowUp } from "lucide-react";
import ReactMarkdown from "react-markdown";
import remarkGfm from "remark-gfm";

type Message = {
  id?: string;
  role: "user" | "ai";
  content: string;
};

type Conversation = {
  id: string;
  title: string;
  updated_at: string;
};

export default function ChatInterface() {
  const { user, isLoaded } = useUser();
  const router = useRouter();

  const [conversations, setConversations] = useState<Conversation[]>([]);
  const [activeConvId, setActiveConvId] = useState<string | null>(null);
  
  const [messages, setMessages] = useState<Message[]>([]);
  const [input, setInput] = useState("");
  const [isLoading, setIsLoading] = useState(false);
  const messagesEndRef = useRef<HTMLDivElement>(null);

  const scrollToBottom = () => {
    messagesEndRef.current?.scrollIntoView({ behavior: "smooth" });
  };

  useEffect(() => {
    scrollToBottom();
  }, [messages]);

  // Check Onboarding
  useEffect(() => {
    if (user && user.unsafeMetadata && !user.unsafeMetadata.onboardingComplete) {
      router.push("/onboarding");
    }
  }, [user, router]);

  const fetchConversations = async () => {
    if (user?.id) {
      const { data } = await supabase
        .from("conversations")
        .select("*")
        .eq("user_id", user.id)
        .order("updated_at", { ascending: false });
      if (data) setConversations(data as Conversation[]);
    }
  };

  useEffect(() => {
    if (isLoaded) fetchConversations();
  }, [user?.id, isLoaded]);

  useEffect(() => {
    const fetchMessages = async () => {
      if (activeConvId) {
        const { data } = await supabase
          .from("messages")
          .select("*")
          .eq("conversation_id", activeConvId)
          .order("created_at", { ascending: true });
        if (data) setMessages(data as Message[]);
      } else {
        setMessages([]);
      }
    };
    fetchMessages();
  }, [activeConvId]);

  const createNewChat = () => {
    setActiveConvId(null);
    setMessages([]);
  };

  const handleSuggestion = (text: string) => {
    setInput(text);
  };

  const handleSubmit = async (e?: React.FormEvent) => {
    if (e) e.preventDefault();
    if (!input.trim() || isLoading) return;

    const userMessage = input;
    setInput("");
    
    setMessages((prev) => [...prev, { role: "user", content: userMessage }]);
    setIsLoading(true);

    let currentConvId = activeConvId;

    if (!currentConvId && user?.id) {
      const title = userMessage.slice(0, 30) + (userMessage.length > 30 ? "..." : "");
      const { data } = await supabase.from("conversations").insert({
        user_id: user.id,
        title: title
      }).select().single();
      
      if (data) {
        currentConvId = data.id;
        setActiveConvId(data.id);
        setConversations(prev => [data as Conversation, ...prev]);
      }
    }

    if (user?.id && currentConvId) {
      await supabase.from("messages").insert({
        conversation_id: currentConvId,
        user_id: user.id,
        role: "user",
        content: userMessage
      });
      await supabase.from("conversations").update({ updated_at: new Date().toISOString() }).eq("id", currentConvId);
    }

    setMessages((prev) => [...prev, { role: "ai", content: "" }]);
    let finalAiContent = "";

    try {
      const response = await fetch("http://localhost:8000/legal-query", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          user_id: user?.id || "web-user",
          region: (user?.unsafeMetadata?.region as string) || "India",
          question: userMessage,
          history: messages.map(m => ({ role: m.role, content: m.content })),
        }),
      });

      if (!response.body) throw new Error("No response body");

      const reader = response.body.getReader();
      const decoder = new TextDecoder();
      let done = false;
      let buffer = "";

      while (!done) {
        const { value, done: readerDone } = await reader.read();
        done = readerDone;
        if (value) {
          buffer += decoder.decode(value, { stream: true });
          const lines = buffer.split("\n\n");
          buffer = lines.pop() || ""; // Keep incomplete chunk in buffer
          
          for (const line of lines) {
            if (line.startsWith("data: ")) {
              try {
                const data = JSON.parse(line.slice(6));
                if (data.text) {
                  finalAiContent += data.text;
                  setMessages((prev) => {
                    const newMessages = [...prev];
                    const lastMsg = newMessages[newMessages.length - 1];
                    if (lastMsg.role === "ai") {
                      lastMsg.content = finalAiContent;
                    }
                    return newMessages;
                  });
                }
              } catch (e) {
                // Ignore
              }
            }
          }
        }
      }

      if (user?.id && currentConvId && finalAiContent) {
        await supabase.from("messages").insert({
          conversation_id: currentConvId,
          user_id: user.id,
          role: "ai",
          content: finalAiContent
        });
      }
    } catch (error) {
      setMessages((prev) => {
        const newMessages = [...prev];
        const lastMsg = newMessages[newMessages.length - 1];
        if (lastMsg.role === "ai" && lastMsg.content === "") {
            lastMsg.content = "Sorry, I encountered an error connecting to the server.";
        }
        return newMessages;
      });
    } finally {
      setIsLoading(false);
      // Refresh conversations list to update 'updated_at' order
      fetchConversations();
    }
  };

  return (
    <div className="flex h-full w-full bg-background overflow-hidden font-sans">
      
      {/* 1. Left Navigation Sidebar with History */}
      <Sidebar 
        onNewChat={createNewChat} 
        conversations={conversations}
        activeConvId={activeConvId}
        onSelectConv={setActiveConvId}
      />

      {/* 2. Main Chat Area */}
      <main className="flex-1 flex flex-col h-full relative bg-background overflow-hidden min-h-0">
        
        {/* Background Grid Pattern */}
        <div className="absolute inset-0 bg-grid-pattern pointer-events-none z-0"></div>

        {/* Background Glowing Sphere (Only visible when empty in Dark Mode) */}
        {messages.length === 0 && (
          <div className="absolute top-0 left-1/2 -translate-x-1/2 w-[600px] h-[400px] bg-primary/20 blur-[120px] rounded-full pointer-events-none z-0 dark:opacity-40 opacity-10"></div>
        )}

        <div className="flex-1 overflow-y-auto p-4 sm:p-8 flex flex-col items-center min-h-0 relative z-10">
          <div className="w-full max-w-3xl flex-1 flex flex-col">
            {messages.length === 0 ? (
              <div className="flex flex-col h-full justify-center">
                <h1 className="text-4xl sm:text-5xl font-medium tracking-tight text-foreground mb-2">
                  Hey! {user?.firstName || 'Guest'}
                </h1>
                <h2 className="text-4xl sm:text-5xl font-medium tracking-tight text-muted-foreground mb-12">
                  What can I help with?
                </h2>
                
                {/* Suggestion Chips */}
                <div className="grid grid-cols-1 sm:grid-cols-3 gap-4 mb-8">
                  <button onClick={() => handleSuggestion("I need help understanding BNS Section 378.")} className="p-4 rounded-2xl bg-card border border-border text-left hover:border-primary/50 hover:shadow-md transition-all group flex flex-col gap-2 relative overflow-hidden">
                    <div className="absolute inset-0 bg-blue-500/5 dark:bg-blue-500/10 opacity-0 group-hover:opacity-100 transition-opacity"></div>
                    <span className="bg-blue-100 dark:bg-blue-900/30 text-blue-800 dark:text-blue-300 text-xs font-semibold px-2.5 py-1 rounded-md w-fit">BNS Laws</span>
                    <span className="text-sm text-muted-foreground mt-1">Help me understand BNS Section 378 (Theft)</span>
                  </button>
                  <button onClick={() => handleSuggestion("What are my rights if arrested by police?")} className="p-4 rounded-2xl bg-card border border-border text-left hover:border-primary/50 hover:shadow-md transition-all group flex flex-col gap-2 relative overflow-hidden">
                    <div className="absolute inset-0 bg-rose-500/5 dark:bg-rose-500/10 opacity-0 group-hover:opacity-100 transition-opacity"></div>
                    <span className="bg-rose-100 dark:bg-rose-900/30 text-rose-800 dark:text-rose-300 text-xs font-semibold px-2.5 py-1 rounded-md w-fit">Rights</span>
                    <span className="text-sm text-muted-foreground mt-1">What are my legal rights during a police arrest?</span>
                  </button>
                  <button onClick={() => handleSuggestion("Draft a rental agreement clause for eviction.")} className="p-4 rounded-2xl bg-card border border-border text-left hover:border-primary/50 hover:shadow-md transition-all group flex flex-col gap-2 relative overflow-hidden">
                    <div className="absolute inset-0 bg-emerald-500/5 dark:bg-emerald-500/10 opacity-0 group-hover:opacity-100 transition-opacity"></div>
                    <span className="bg-emerald-100 dark:bg-emerald-900/30 text-emerald-800 dark:text-emerald-300 text-xs font-semibold px-2.5 py-1 rounded-md w-fit">Drafting</span>
                    <span className="text-sm text-muted-foreground mt-1">Draft a rental agreement clause for eviction</span>
                  </button>
                </div>
              </div>
            ) : (
              <div className="space-y-6 pb-4">
                {messages.map((msg, i) => (
                  <div key={i} className={`flex ${msg.role === "user" ? "justify-end" : "justify-start"}`}>
                    <div
                      className={`max-w-[85%] sm:max-w-[80%] rounded-2xl px-5 py-3 shadow-sm text-[15px] ${
                        msg.role === "user"
                          ? "bg-primary text-primary-foreground rounded-tr-sm"
                          : "bg-card text-card-foreground border border-border rounded-tl-sm leading-relaxed whitespace-pre-wrap"
                      }`}
                    >
                      {msg.role === "ai" && !msg.content && isLoading ? (
                          <div className="flex gap-1 items-center h-6">
                              <div className="w-1.5 h-1.5 bg-muted-foreground rounded-full animate-bounce [animation-delay:-0.3s]"></div>
                              <div className="w-1.5 h-1.5 bg-muted-foreground rounded-full animate-bounce [animation-delay:-0.15s]"></div>
                              <div className="w-1.5 h-1.5 bg-muted-foreground rounded-full animate-bounce"></div>
                          </div>
                      ) : msg.role === "ai" ? (
                          <div className="prose prose-sm dark:prose-invert max-w-none prose-p:leading-relaxed prose-pre:bg-black/50 prose-pre:border prose-pre:border-border prose-headings:font-semibold prose-a:text-blue-500">
                            <ReactMarkdown remarkPlugins={[remarkGfm]}>
                              {msg.content}
                            </ReactMarkdown>
                          </div>
                      ) : (
                          msg.content
                      )}
                    </div>
                  </div>
                ))}
                <div ref={messagesEndRef} />
              </div>
            )}
          </div>
        </div>

        {/* Floating Input Area */}
        <div className="p-4 sm:p-6 w-full max-w-3xl mx-auto shrink-0 mb-2 z-10">
          <form onSubmit={handleSubmit} className="relative flex flex-col bg-slate-50 dark:bg-[#1e2532] border border-slate-200 dark:border-[#2e3746] shadow-2xl rounded-3xl overflow-hidden transition-all">
            
            <div className="px-5 pt-4 flex flex-col text-slate-400 dark:text-slate-300">
              <Sparkles size={18} className="mb-2 text-slate-400 dark:text-slate-400" />
              
              <textarea
                value={input}
                onChange={(e) => setInput(e.target.value)}
                onKeyDown={(e) => {
                  if (e.key === "Enter" && !e.shiftKey) {
                    e.preventDefault();
                    handleSubmit();
                  }
                }}
                placeholder="Ask me anything......."
                className="w-full resize-none bg-transparent py-2 text-slate-800 dark:text-slate-200 placeholder:text-slate-400 dark:placeholder:text-slate-400 focus:outline-none min-h-[40px] max-h-[200px] text-[15px]"
                rows={1}
                disabled={isLoading || !user}
              />
            </div>
            
            <div className="mx-5 border-b border-slate-200 dark:border-[#2e3746] mb-3 mt-1"></div>
            
            <div className="flex items-center justify-between px-5 pb-4">
              <button type="button" className="px-3 py-1.5 bg-slate-200 hover:bg-slate-300 dark:bg-[#344050] dark:hover:bg-[#3d4b5d] text-slate-700 dark:text-slate-200 rounded-lg transition-colors flex items-center text-xs font-medium gap-2">
                <Paperclip size={14} /> Attach file
              </button>
              
              <button
                type="submit"
                disabled={!input.trim() || isLoading || !user}
                className="w-10 h-10 rounded-xl bg-blue-600 hover:bg-blue-500 dark:bg-teal-400 dark:hover:bg-teal-300 text-white dark:text-black transition-all flex items-center justify-center disabled:opacity-50 disabled:cursor-not-allowed shadow-md shadow-blue-600/20 dark:shadow-teal-400/20"
                aria-label="Send message"
              >
                <ArrowUp size={20} strokeWidth={2.5} />
              </button>
            </div>
          </form>
        </div>
      </main>

    </div>
  );
}
