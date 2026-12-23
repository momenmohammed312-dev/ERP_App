import React, { useState } from 'react';
import { Lock, Mail, LogIn, ShieldCheck, AlertCircle } from 'lucide-react';
import { api } from '../services/api';

export default function LoginScreen({ onAuthenticated }) {
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');

  const handleSubmit = async (e) => {
    e.preventDefault();
    setError('');
    setLoading(true);
    try {
      const data = await api.signIn(email.trim(), password);
      onAuthenticated(data.session);
    } catch (err) {
      const msg = err?.message || '';
      if (msg.toLowerCase().includes('invalid login credentials')) {
        setError('البريد الإلكتروني أو كلمة المرور غير صحيحة.');
      } else {
        setError(msg || 'تعذر تسجيل الدخول. تأكد من الاتصال بالإنترنت.');
      }
    } finally {
      setLoading(false);
    }
  };

  return (
    <div
      dir="rtl"
      className="min-h-screen bg-[#F8FAFC] flex items-center justify-center p-4 font-['Cairo',sans-serif]"
    >
      <div className="w-full max-w-md bg-white border border-slate-200 rounded-3xl shadow-xl shadow-slate-200/50 overflow-hidden">
        {/* Top Accent Banner — Light White & Blue Identity */}
        <div className="bg-gradient-to-b from-[#EFF6FF] via-[#F8FBFF] to-white border-b border-slate-100 px-8 py-8 text-center relative overflow-hidden">
          <div className="pointer-events-none absolute -top-12 -right-12 w-36 h-36 rounded-full bg-blue-400/10 blur-2xl" />
          <div className="pointer-events-none absolute -bottom-12 -left-12 w-36 h-36 rounded-full bg-sky-300/15 blur-2xl" />

          <div className="relative flex items-center justify-center gap-3 mb-4">
            <div className="w-14 h-14 rounded-2xl overflow-hidden border border-sky-200/80 bg-white shadow-sm shadow-blue-500/10 flex items-center justify-center">
              <img
                src="/madar_logo_light.png"
                alt="شعار مدار ERP"
                className="w-full h-full object-cover"
                onError={(e) => {
                  e.currentTarget.style.display = 'none';
                }}
              />
            </div>
            <span className="text-slate-300 text-lg font-light select-none">×</span>
            <div className="w-14 h-14 rounded-2xl overflow-hidden border border-slate-200 bg-[#0A0A0A] shadow-sm flex items-center justify-center">
              <img
                src="/mo2_logo.svg"
                alt="MO2 Development"
                className="w-full h-full object-contain"
              />
            </div>
          </div>
          <div className="relative inline-flex items-center gap-1.5 px-2.5 py-0.5 mb-2 rounded-full bg-blue-50 border border-blue-200/80 text-[10px] font-bold tracking-wide text-blue-700" dir="ltr">
            <span>MO2 Development</span>
          </div>
          <h1 className="relative text-xl font-extrabold text-slate-900 tracking-tight">
            مِدار ERP — بوابة التراخيص السحابية
          </h1>
          <p className="relative text-xs text-slate-500 mt-1.5">
            تسجيل دخول خاص بإدارة النظام والمبيعات فقط
          </p>
        </div>

        {/* Form */}
        <form onSubmit={handleSubmit} className="p-8 space-y-5">
          {error && (
            <div className="p-3.5 rounded-xl bg-rose-50 border border-rose-200 text-rose-700 text-xs font-semibold flex items-start gap-2.5">
              <AlertCircle className="w-4 h-4 shrink-0 mt-0.5" />
              <span>{error}</span>
            </div>
          )}

          <div>
            <label className="block text-xs font-bold text-slate-700 mb-1.5">
              البريد الإلكتروني
            </label>
            <div className="relative">
              <Mail className="w-4 h-4 text-slate-400 absolute right-3.5 top-1/2 -translate-y-1/2" />
              <input
                type="email"
                required
                autoComplete="email"
                dir="ltr"
                value={email}
                onChange={(e) => setEmail(e.target.value)}
                placeholder="admin@example.com"
                className="w-full pr-10 pl-4 py-3 rounded-xl bg-slate-50 border border-slate-200 text-xs text-slate-900 placeholder-slate-400 focus:outline-none focus:border-blue-600 focus:bg-white transition-all font-mono text-left"
              />
            </div>
          </div>

          <div>
            <label className="block text-xs font-bold text-slate-700 mb-1.5">
              كلمة المرور
            </label>
            <div className="relative">
              <Lock className="w-4 h-4 text-slate-400 absolute right-3.5 top-1/2 -translate-y-1/2" />
              <input
                type="password"
                required
                autoComplete="current-password"
                dir="ltr"
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                placeholder="••••••••••••"
                className="w-full pr-10 pl-4 py-3 rounded-xl bg-slate-50 border border-slate-200 text-xs text-slate-900 placeholder-slate-400 focus:outline-none focus:border-blue-600 focus:bg-white transition-all font-mono text-left"
              />
            </div>
          </div>

          <button
            type="submit"
            disabled={loading}
            className="w-full flex items-center justify-center gap-2 py-3 rounded-xl bg-blue-600 hover:bg-blue-500 text-white font-bold text-sm shadow-sm transition-all disabled:opacity-60"
          >
            <LogIn className="w-4 h-4" />
            <span>{loading ? 'جاري التحقق...' : 'دخول إلى لوحة التحكم'}</span>
          </button>

          <div className="pt-3 border-t border-slate-100 flex items-center justify-center gap-2 text-[11px] text-slate-500">
            <ShieldCheck className="w-4 h-4 text-emerald-600" />
            <span>محمي بتشفير RS256 وسياسات Supabase RLS</span>
          </div>
          <div className="flex items-center justify-center gap-2 text-[10px] text-slate-400" dir="ltr">
            <img src="/mo2_logo.svg" alt="MO2" className="w-4 h-4 rounded-md" />
            <span>Powered by MO2 Development</span>
          </div>
        </form>
      </div>
    </div>
  );
}
