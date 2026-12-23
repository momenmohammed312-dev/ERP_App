import React, { useState } from 'react';
import { X, Server, Cloud, ShieldCheck, CheckCircle } from 'lucide-react';
import { api } from '../services/api';

export default function ConfigModal({ isOpen, onClose, onSaveConfig }) {
  const [config, setConfig] = useState(() => api.loadConfig());
  const [savedSuccess, setSavedSuccess] = useState(false);

  if (!isOpen) return null;

  const isDev = import.meta.env.DEV;
  const apiHealthUrl = typeof window !== 'undefined' ? `${window.location.origin}/api/license` : '/api/license';

  const handleSubmit = (e) => {
    e.preventDefault();
    api.saveConfig(config);
    onSaveConfig(api.loadConfig());
    setSavedSuccess(true);
    setTimeout(() => {
      setSavedSuccess(false);
      onClose();
    }, 900);
  };

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-slate-900/40 backdrop-blur-xs">
      <div className="relative w-full max-w-xl rounded-2xl bg-white border border-slate-200 shadow-xl overflow-hidden">
        <div className="flex items-center justify-between px-6 py-4 border-b border-slate-100 bg-slate-50/50">
          <div className="flex items-center gap-3">
            <div className="p-2.5 rounded-xl bg-blue-50 text-blue-600 border border-blue-200">
              <Server className="w-5 h-5" />
            </div>
            <div>
              <h2 className="text-sm font-bold text-slate-900">
                حالة الربط السحابي والأمان
              </h2>
              <p className="text-xs text-slate-500">
                جميع المفاتيح الخاصة محفوظة على السيرفر فقط (Zero Client Secrets)
              </p>
            </div>
          </div>
          <button
            onClick={onClose}
            className="p-1.5 rounded-lg text-slate-400 hover:text-slate-600 hover:bg-slate-100"
          >
            <X className="w-5 h-5" />
          </button>
        </div>

        <form onSubmit={handleSubmit} className="p-6 space-y-4 text-xs">
          <div className="p-4 rounded-xl bg-emerald-50 border border-emerald-200 space-y-2">
            <div className="flex items-center gap-2 font-bold text-emerald-900">
              <ShieldCheck className="w-4 h-4 text-emerald-600" />
              <span>حماية الإنتاج مُفعّلة</span>
            </div>
            <p className="text-[11px] text-emerald-800 leading-relaxed">
              لا يتم تخزين أي مفتاح <code>service_role</code> أو <code>LICENSE_PRIVATE_KEY</code> في المتصفح. الدخول محمي بـ Supabase Auth وسياسات RLS على مستوى كل جدول.
            </p>
          </div>

          <div className="space-y-2.5 bg-slate-50 border border-slate-200 rounded-xl p-4">
            <div className="flex items-center justify-between">
              <span className="text-slate-500 font-bold">وضع التشغيل الحالي</span>
              <span className="font-bold text-slate-900 flex items-center gap-1.5">
                <Cloud className="w-3.5 h-3.5 text-blue-600" />
                {config.mode === 'supabase' ? 'Supabase Cloud + Vercel API' : 'المحاكي المحلي (Dev)'}
              </span>
            </div>
            <div className="flex items-center justify-between gap-4">
              <span className="text-slate-500 font-bold shrink-0">نقطة API للتطبيقات</span>
              <code dir="ltr" className="text-[11px] font-mono bg-white border border-slate-200 px-2 py-1 rounded text-blue-700 truncate">
                {config.mode === 'supabase' ? apiHealthUrl : `${config.simulatorUrl}/license_api`}
              </code>
            </div>
          </div>

          {isDev && (
            <div className="space-y-3 pt-2 border-t border-slate-100">
              <div className="font-bold text-slate-700">تبديل بيئة التطوير (Dev Only)</div>
              <div className="grid grid-cols-2 gap-2.5">
                <button
                  type="button"
                  onClick={() => setConfig({ ...config, mode: 'supabase' })}
                  className={`p-3 rounded-xl border text-right font-bold ${
                    config.mode === 'supabase'
                      ? 'bg-blue-50 border-blue-600 text-blue-900'
                      : 'bg-white border-slate-200 text-slate-600'
                  }`}
                >
                  Supabase Cloud
                </button>
                <button
                  type="button"
                  onClick={() => setConfig({ ...config, mode: 'simulator' })}
                  className={`p-3 rounded-xl border text-right font-bold ${
                    config.mode === 'simulator'
                      ? 'bg-blue-50 border-blue-600 text-blue-900'
                      : 'bg-white border-slate-200 text-slate-600'
                  }`}
                >
                  المحاكي المحلي
                </button>
              </div>
              {config.mode === 'simulator' && (
                <input
                  type="text"
                  dir="ltr"
                  value={config.simulatorUrl}
                  onChange={(e) => setConfig({ ...config, simulatorUrl: e.target.value })}
                  className="w-full px-3 py-2 rounded-xl bg-slate-50 border border-slate-200 text-xs font-mono text-left"
                />
              )}
            </div>
          )}

          <div className="flex items-center justify-end gap-2 pt-3 border-t border-slate-100">
            <button
              type="button"
              onClick={onClose}
              className="px-4 py-2 rounded-xl bg-slate-100 hover:bg-slate-200 text-slate-700 font-bold"
            >
              إغلاق
            </button>
            {isDev && (
              <button
                type="submit"
                className="flex items-center gap-2 px-5 py-2 rounded-xl bg-blue-600 hover:bg-blue-500 text-white font-bold"
              >
                {savedSuccess ? (
                  <>
                    <CheckCircle className="w-4 h-4" />
                    <span>تم الحفظ</span>
                  </>
                ) : (
                  <span>حفظ التبديل</span>
                )}
              </button>
            )}
          </div>
        </form>
      </div>
    </div>
  );
}
