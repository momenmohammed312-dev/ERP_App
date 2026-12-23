import React, { useState } from 'react';
import { FlaskConical, Search, Clock, ArrowUpRight, CheckCircle2, Monitor } from 'lucide-react';
import { APP_FLAVORS } from '../config/modules';

function getDaysRemaining(expiryDate) {
  if (!expiryDate) return null;
  return Math.ceil((new Date(expiryDate) - new Date()) / 86400_000);
}

export default function TrialsView({ trials = [], loading, onConvertTrial }) {
  const [search, setSearch] = useState('');

  const filtered = trials.filter((t) => {
    const q = search.toLowerCase();
    return (
      (t.device_name || '').toLowerCase().includes(q) ||
      (t.hardware_id || '').toLowerCase().includes(q) ||
      (t.flavor || '').toLowerCase().includes(q)
    );
  });

  const activeTrials = trials.filter((t) => {
    if (t.converted_license_id) return false;
    const d = getDaysRemaining(t.expires_at);
    return d === null || d > 0;
  }).length;

  const convertedCount = trials.filter((t) => Boolean(t.converted_license_id)).length;

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 p-6 rounded-2xl bg-white border border-slate-200/90 shadow-xs">
        <div className="flex items-center gap-3">
          <div className="p-3 rounded-xl bg-amber-50 text-amber-600 border border-amber-200/60">
            <FlaskConical className="w-6 h-6" />
          </div>
          <div>
            <h2 className="text-base font-extrabold text-slate-900">
              متابعة النسخ التجريبية (Trials)
            </h2>
            <p className="text-xs text-slate-500 mt-0.5">
              كل جهاز شغّل النسخة التجريبية ومعه إنترنت يظهر هنا تلقائياً — {activeTrials} نشط · {convertedCount} تم تحويله لمدفوع
            </p>
          </div>
        </div>

        <div className="relative sm:w-72">
          <Search className="w-4 h-4 text-slate-400 absolute right-3 top-1/2 -translate-y-1/2" />
          <input
            type="text"
            placeholder="بحث بالجهاز أو Hardware ID..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            className="w-full pr-9 pl-3 py-2 rounded-xl bg-slate-50 border border-slate-200 text-xs text-slate-900 placeholder-slate-400 focus:outline-none focus:border-blue-500 focus:bg-white"
          />
        </div>
      </div>

      {/* Table */}
      <div className="rounded-2xl border border-slate-200/90 bg-white shadow-xs overflow-hidden">
        <div className="overflow-x-auto">
          <table className="w-full text-right text-xs">
            <thead>
              <tr className="border-b border-slate-100 bg-slate-50/70 text-[11px] font-bold text-slate-500">
                <th className="py-3.5 px-5">الجهاز والنسخة</th>
                <th className="py-3.5 px-5">معرّف العتاد (Hardware ID)</th>
                <th className="py-3.5 px-5">أول تشغيل / آخر ظهور</th>
                <th className="py-3.5 px-5">المدة المتبقية</th>
                <th className="py-3.5 px-5">الحالة</th>
                <th className="py-3.5 px-5 text-center">تحويل لمدفوع</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100">
              {loading ? (
                <tr>
                  <td colSpan="6" className="py-12 text-center text-slate-400 text-xs">
                    جاري تحميل النسخ التجريبية...
                  </td>
                </tr>
              ) : filtered.length === 0 ? (
                <tr>
                  <td colSpan="6" className="py-12 text-center text-slate-400">
                    <FlaskConical className="w-8 h-8 mx-auto mb-2 opacity-40" />
                    <p className="text-xs font-semibold">لا توجد نسخ تجريبية مسجلة حتى الآن</p>
                  </td>
                </tr>
              ) : (
                filtered.map((trial) => {
                  const days = getDaysRemaining(trial.expires_at);
                  const isExpired = days !== null && days <= 0;
                  const isConverted = Boolean(trial.converted_license_id);
                  const flavorLabel = APP_FLAVORS.find((f) => f.id === trial.flavor)?.name || trial.flavor || 'base';

                  return (
                    <tr key={trial.id} className="hover:bg-slate-50/80 transition-colors">
                      <td className="py-3.5 px-5">
                        <div className="font-bold text-slate-900 flex items-center gap-1.5">
                          <Monitor className="w-3.5 h-3.5 text-amber-600" />
                          <span>{trial.device_name || 'جهاز تجريبي'}</span>
                        </div>
                        <div className="text-[11px] text-slate-500 mt-0.5 flex items-center gap-2">
                          <span>{flavorLabel}</span>
                          {trial.app_version && (
                            <span className="font-mono text-[10px] px-1.5 py-0.5 rounded bg-slate-100 text-slate-600">
                              v{trial.app_version}
                            </span>
                          )}
                        </div>
                      </td>

                      <td className="py-3.5 px-5 font-mono text-[11px] text-slate-600">
                        <span title={trial.hardware_id}>
                          {(trial.hardware_id || '').slice(0, 18)}
                          {(trial.hardware_id || '').length > 18 ? '…' : ''}
                        </span>
                      </td>

                      <td className="py-3.5 px-5 text-[11px] text-slate-600">
                        <div>أول ظهور: {trial.first_seen ? new Date(trial.first_seen).toLocaleDateString('ar-EG') : '—'}</div>
                        <div className="text-slate-400 mt-0.5">
                          آخر اتصال: {trial.last_seen ? new Date(trial.last_seen).toLocaleString('ar-EG') : '—'}
                        </div>
                      </td>

                      <td className="py-3.5 px-5">
                        {isConverted ? (
                          <span className="inline-flex items-center gap-1 text-[10px] font-bold text-emerald-700 bg-emerald-50 px-2 py-0.5 rounded-full border border-emerald-200">
                            <CheckCircle2 className="w-3 h-3" /> تم التحويل
                          </span>
                        ) : isExpired ? (
                          <span className="inline-flex items-center gap-1 text-[10px] font-bold text-rose-700 bg-rose-50 px-2 py-0.5 rounded-full border border-rose-200">
                            <Clock className="w-3 h-3" /> انتهت التجربة
                          </span>
                        ) : (
                          <span className="inline-flex items-center gap-1 text-[10px] font-bold text-amber-800 bg-amber-50 px-2 py-0.5 rounded-full border border-amber-200">
                            <Clock className="w-3 h-3" /> متبقي {days ?? trial.trial_days} يوم
                          </span>
                        )}
                      </td>

                      <td className="py-3.5 px-5">
                        <span className={`text-[10px] font-bold px-2 py-0.5 rounded-full border ${
                          isConverted
                            ? 'bg-emerald-50 text-emerald-700 border-emerald-200'
                            : isExpired
                              ? 'bg-rose-50 text-rose-700 border-rose-200'
                              : 'bg-blue-50 text-blue-700 border-blue-200'
                        }`}>
                          {isConverted ? 'عميل مدفوع' : isExpired ? 'فرصة تجديد' : 'تجربة نشطة'}
                        </span>
                      </td>

                      <td className="py-3.5 px-5 text-center">
                        {!isConverted ? (
                          <button
                            onClick={() => onConvertTrial(trial)}
                            className="inline-flex items-center gap-1 px-3 py-1.5 rounded-xl bg-blue-600 hover:bg-blue-500 text-white text-[11px] font-bold transition-colors"
                          >
                            <span>ترقية لمدفوع</span>
                            <ArrowUpRight className="w-3.5 h-3.5" />
                          </button>
                        ) : (
                          <span className="text-[11px] text-slate-400">مربوط</span>
                        )}
                      </td>
                    </tr>
                  );
                })
              )}
            </tbody>
          </table>
        </div>
      </div>
    </div>
  );
}
