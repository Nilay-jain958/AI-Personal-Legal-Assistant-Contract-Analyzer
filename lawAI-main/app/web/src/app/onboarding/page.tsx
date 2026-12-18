"use client";

import { useUser } from "@clerk/nextjs";
import { useRouter } from "next/navigation";
import { useState } from "react";
import { Scale } from "lucide-react";

const INDIAN_STATES = [
  "Andhra Pradesh", "Arunachal Pradesh", "Assam", "Bihar", "Chhattisgarh",
  "Goa", "Gujarat", "Haryana", "Himachal Pradesh", "Jharkhand", "Karnataka",
  "Kerala", "Madhya Pradesh", "Maharashtra", "Manipur", "Meghalaya", "Mizoram",
  "Nagaland", "Odisha", "Punjab", "Rajasthan", "Sikkim", "Tamil Nadu",
  "Telangana", "Tripura", "Uttar Pradesh", "Uttarakhand", "West Bengal",
  "Delhi", "Jammu and Kashmir", "Chandigarh"
];

export default function Onboarding() {
  const { user, isLoaded } = useUser();
  const router = useRouter();
  const [state, setState] = useState("");
  const [loading, setLoading] = useState(false);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!state) return;
    
    setLoading(true);
    
    try {
      await user?.update({
        unsafeMetadata: {
          region: state,
          onboardingComplete: true
        }
      });
      
      router.push("/");
    } catch (err) {
      console.error(err);
    } finally {
      setLoading(false);
    }
  };

  if (!isLoaded) return (
    <div className="h-full w-full flex items-center justify-center">
      <div className="w-6 h-6 border-2 border-primary border-t-transparent rounded-full animate-spin"></div>
    </div>
  );

  return (
    <div className="h-full w-full flex flex-col items-center justify-center p-4 relative">
      
      {/* Background Decor */}
      <div className="absolute inset-0 bg-grid-pattern pointer-events-none opacity-50 dark:opacity-20 z-0"></div>
      <div className="absolute top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2 w-[500px] h-[500px] bg-primary/20 blur-[120px] rounded-full pointer-events-none z-0 dark:opacity-30 opacity-10"></div>

      <div className="max-w-md w-full bg-card/80 backdrop-blur-xl rounded-3xl border border-border p-8 sm:p-10 shadow-2xl z-10">
        <div className="text-center mb-10 flex flex-col items-center">
          <div className="w-16 h-16 rounded-2xl bg-primary text-primary-foreground flex items-center justify-center shadow-lg shadow-primary/20 mb-6">
            <Scale size={32} />
          </div>
          <h1 className="text-2xl sm:text-3xl font-semibold tracking-tight text-foreground mb-3">Welcome to Law AI</h1>
          <p className="text-muted-foreground text-sm">To provide accurate legal information, please tell us your region.</p>
        </div>
        
        <form onSubmit={handleSubmit} className="space-y-6">
          <div className="space-y-2">
            <label className="text-sm font-medium text-foreground ml-1">Select your State/UT</label>
            <div className="relative">
              <select 
                value={state}
                onChange={(e) => setState(e.target.value)}
                required
                className="w-full rounded-2xl bg-input border border-border px-5 py-3.5 text-foreground focus:outline-none focus:ring-1 focus:ring-primary focus:border-primary appearance-none transition-all"
              >
                <option value="" disabled>Choose a state...</option>
                {INDIAN_STATES.map(s => (
                  <option key={s} value={s}>{s}</option>
                ))}
              </select>
              {/* Custom Dropdown Arrow */}
              <div className="pointer-events-none absolute inset-y-0 right-0 flex items-center px-4 text-muted-foreground">
                <svg className="fill-current h-4 w-4" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 20 20"><path d="M9.293 12.95l.707.707L15.657 8l-1.414-1.414L10 10.828 5.757 6.586 4.343 8z"/></svg>
              </div>
            </div>
          </div>
          
          <button 
            type="submit"
            disabled={!state || loading}
            className="w-full bg-primary hover:bg-primary/90 disabled:opacity-50 disabled:cursor-not-allowed text-primary-foreground font-medium py-3.5 rounded-2xl transition-all shadow-lg shadow-primary/25 mt-4"
          >
            {loading ? "Saving..." : "Continue to Chat"}
          </button>
        </form>
      </div>
    </div>
  );
}
