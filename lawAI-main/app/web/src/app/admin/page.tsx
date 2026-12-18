"use client";

import { useState, useEffect } from "react";
import { Sidebar } from "@/components/Sidebar";
import { supabase } from "@/lib/supabaseClient";
import { UploadCloud, Trash2, ShieldAlert, Loader2, ArrowLeft, Database } from "lucide-react";
import Link from "next/link";

type Law = {
  id: string;
  act_name: string;
  section_number: string;
  content: string;
};

export default function AdminDashboard() {
  const [laws, setLaws] = useState<Law[]>([]);
  const [loading, setLoading] = useState(true);
  const [uploading, setUploading] = useState(false);
  const [actName, setActName] = useState("");
  const [file, setFile] = useState<File | null>(null);

  useEffect(() => {
    fetchLaws();
  }, []);

  const fetchLaws = async () => {
    setLoading(true);
    try {
      const res = await fetch("http://localhost:8000/api/laws");
      const data = await res.json();
      if (data.status === "success") {
        setLaws(data.laws);
      }
    } catch (e) {
      console.error(e);
    }
    setLoading(false);
  };

  const handleUpload = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!file || !actName) return;

    setUploading(true);
    const formData = new FormData();
    formData.append("file", file);
    formData.append("act_name", actName);

    try {
      const res = await fetch("http://localhost:8000/api/ingest", {
        method: "POST",
        body: formData,
      });
      const result = await res.json();
      if (result.status === "success") {
        alert(`Successfully ingested ${result.chunks_stored} chunks!`);
        setFile(null);
        setActName("");
        fetchLaws(); // Refresh list
      } else {
        alert(`Error: ${result.message}`);
      }
    } catch (err) {
      alert("Failed to connect to backend server.");
    } finally {
      setUploading(false);
    }
  };

  const handleDelete = async (id: string) => {
    if (!confirm("Are you sure you want to delete this section?")) return;
    
    try {
      await fetch(`http://localhost:8000/api/laws/${id}`, { method: "DELETE" });
      fetchLaws();
    } catch (e) {
      alert("Failed to delete.");
    }
  };

  const handleDeleteAct = async (targetActName: string) => {
    if (!confirm(`Are you sure you want to delete ALL sections from "${targetActName}"?`)) return;
    
    try {
      await fetch(`http://localhost:8000/api/laws/act/${targetActName}`, { method: "DELETE" });
      fetchLaws();
    } catch (e) {
      alert("Failed to delete.");
    }
  };

  return (
    <div className="flex h-screen w-full bg-background overflow-hidden">
      <Sidebar />
      
      <main className="flex-1 overflow-y-auto bg-background relative">
        {/* Background Grid Pattern */}
        <div className="absolute inset-0 bg-grid-pattern pointer-events-none z-0"></div>

        <div className="max-w-5xl mx-auto px-6 py-8 relative z-10">
          
          <div className="flex items-center justify-between mb-8">
            <div>
              <h1 className="text-3xl font-bold text-foreground flex items-center gap-3">
                <ShieldAlert className="text-primary" /> Vector Database Admin
              </h1>
              <p className="text-foreground/70 mt-1 font-medium">Manage the AI's legal knowledge base.</p>
            </div>
            <Link 
              href="/"
              className="px-4 py-2 bg-secondary text-secondary-foreground rounded-lg flex items-center gap-2 hover:bg-secondary/80 transition-colors"
            >
              <ArrowLeft size={16} /> Back to Chat
            </Link>
          </div>

          <div className="grid grid-cols-1 lg:grid-cols-3 gap-8">
            
            {/* Upload Section */}
            <div className="lg:col-span-1">
              <div className="bg-card border border-border rounded-2xl p-6 shadow-sm">
                <h2 className="text-lg font-semibold text-foreground mb-4">Ingest New Law</h2>
                <form onSubmit={handleUpload} className="space-y-4">
                  <div>
                    <label className="text-xs font-bold text-foreground/80 uppercase tracking-wider">Act Name</label>
                    <input 
                      type="text"
                      value={actName}
                      onChange={e => setActName(e.target.value)}
                      placeholder="e.g. Bharatiya Nyaya Sanhita"
                      className="mt-1 w-full bg-input border border-border rounded-xl px-3 py-2 text-sm text-foreground placeholder:text-foreground/50 focus:ring-1 focus:ring-primary outline-none"
                      required
                    />
                  </div>
                  <div>
                    <label className="text-xs font-bold text-foreground/80 uppercase tracking-wider">Document (PDF/TXT)</label>
                    <div className="mt-1 flex justify-center px-6 pt-5 pb-6 border-2 border-border border-dashed rounded-xl bg-background/50 hover:bg-background transition-colors">
                      <div className="space-y-1 text-center">
                        <UploadCloud className="mx-auto h-8 w-8 text-foreground/70" />
                        <div className="flex text-sm text-foreground/90 justify-center mt-2">
                          <label className="relative cursor-pointer rounded-md font-medium text-primary hover:text-primary/80 focus-within:outline-none">
                            <span>Upload a file</span>
                            <input type="file" className="sr-only" onChange={e => setFile(e.target.files?.[0] || null)} required accept=".pdf,.txt" />
                          </label>
                        </div>
                        <p className="text-xs text-foreground/60 mt-1 font-medium">
                          {file ? file.name : "PDF or TXT up to 10MB"}
                        </p>
                      </div>
                    </div>
                  </div>
                  <button 
                    type="submit" 
                    disabled={uploading || !file || !actName}
                    className={`w-full flex justify-center items-center py-3 px-4 border border-transparent rounded-xl shadow-sm text-sm font-bold text-primary-foreground transition-colors ${
                      uploading ? "bg-primary/70 cursor-not-allowed" : "bg-primary hover:bg-primary/90"
                    }`}
                  >
                    {uploading ? (
                      <><Loader2 className="animate-spin mr-2" size={18} /> Processing Document...</>
                    ) : (
                      "Chunk & Embed"
                    )}
                  </button>
                </form>
              </div>
            </div>

            {/* Database View */}
            <div className="lg:col-span-2">
              <div className="bg-card border border-border rounded-2xl shadow-sm flex flex-col h-[600px]">
                <div className="p-6 border-b border-border flex justify-between items-center">
                  <h2 className="text-lg font-semibold text-foreground">Indexed Sections (Latest 50)</h2>
                  <button 
                    onClick={() => handleDeleteAct("Bharatiya Nyaya Sanhita")}
                    className="text-xs text-red-500 hover:text-red-400 bg-red-500/10 px-3 py-1.5 rounded-lg transition-colors"
                  >
                    Delete All "BNS"
                  </button>
                </div>
                
                <div className="flex-1 overflow-y-auto p-0">
                  {loading ? (
                    <div className="flex justify-center items-center h-full text-foreground/70 font-medium">
                      <Loader2 className="animate-spin mr-2" /> Loading Database...
                    </div>
                  ) : laws.length === 0 ? (
                    <div className="flex flex-col items-center justify-center h-full text-foreground/70 p-8 text-center">
                      <Database className="w-12 h-12 mb-3 text-foreground/40" />
                      <p className="font-semibold text-lg text-foreground/80">Your Vector Database is empty.</p>
                      <p className="text-sm mt-1">Upload a PDF to give your AI legal knowledge.</p>
                    </div>
                  ) : (
                    <table className="min-w-full divide-y divide-border">
                      <thead className="bg-muted/50 sticky top-0 backdrop-blur-md">
                        <tr>
                          <th className="px-6 py-3 text-left text-xs font-medium text-muted-foreground uppercase tracking-wider">Act Name</th>
                          <th className="px-6 py-3 text-left text-xs font-medium text-muted-foreground uppercase tracking-wider">Section</th>
                          <th className="px-6 py-3 text-left text-xs font-medium text-muted-foreground uppercase tracking-wider">Content Snippet</th>
                          <th className="px-6 py-3 text-right text-xs font-medium text-muted-foreground uppercase tracking-wider">Action</th>
                        </tr>
                      </thead>
                      <tbody className="bg-transparent divide-y divide-border">
                        {laws.map((law) => (
                          <tr key={law.id} className="hover:bg-muted/20 transition-colors">
                            <td className="px-6 py-4 whitespace-nowrap text-sm font-medium text-foreground">
                              {law.act_name}
                            </td>
                            <td className="px-6 py-4 whitespace-nowrap text-sm text-muted-foreground">
                              {law.section_number}
                            </td>
                            <td className="px-6 py-4 text-sm text-muted-foreground max-w-xs truncate">
                              {law.content}
                            </td>
                            <td className="px-6 py-4 whitespace-nowrap text-right text-sm font-medium">
                              <button 
                                onClick={() => handleDelete(law.id)}
                                className="text-red-500 hover:text-red-400 p-2 rounded-lg hover:bg-red-500/10 transition-colors"
                              >
                                <Trash2 size={16} />
                              </button>
                            </td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  )}
                </div>
              </div>
            </div>

          </div>
        </div>
      </main>
    </div>
  );
}
