import React, { useState, useEffect } from 'react';
import { X, Download, ShieldCheck, AlertCircle } from 'lucide-react';
import { api } from '../services/api';

export default function OfflineExportModal({ isOpen, onClose, license, onExported }) {
  const [hardwareId, setHardwareId] = useState('');
  const [deviceName, setDeviceName] = useState('');
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');

  useEffect(() => {
    if (isOpen && license) {
      setHardwareId(license._prefillHardwareId || '');
      setDeviceName(license.customer_name ? `جهاز ${license.customer_name}` : '');
      setError('');
    }
  }, [isOpen, license]);

  if (!isOpen || !license) return null;

  const handleExport = async (e) => {
    e.preventDefault();
    const hw = hardwareId.trim();
    if (!hw) {
      setError('يرجى إدخال مُعرّف الجهاز (Hardware ID) الظاهر في شاشة التفعيل عند العميل.');
      return;
    }

    setError('');
    setLoading(true);
    try {
      const res = await api.issueOfflineLicenseFile(license.id, {
        hardware_id: hw,
        device_name: deviceName.trim() || undefined,
      });
      onExported(res.filename);
      onClose();
    } catch (err) {
      setError(err?.message || 'تعذر تصدير ملف الترخيص الأوفلاين.');
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-slate-900/40 backdrop-blur-xs">
      <div className="w-full max-w-lg rounded-2xl bg-white border border-slate-200 shadow-xl overflow-hidden">
        <div className="flex items-center justify-between px-6 py-4 border-b border-slate-100 bg-slate-50/50">
          <div className="flex items-center gap-3">
            <div className="p-2 rounded-xl bg-indigo-50 text-indigo-600 border border-indigo-200">
              <Download className="w-5 h-5" />
            </div>
            <div>
              <h2 className="text-sm font-bold text-slate-900">
                تصدير ملف أوفلاين (.madarlicense)
              </h2>
              <p className="text-[11px] text-slate-500 font-mono">
                {license.customer_name} — {license.license_key}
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

        <form onSubmit={handleExport} className="p-6 space-y-4 text-xs">
          {error && (
            <div className="p-3 rounded-xl bg-rose-50 border border-rose-200 text-rose-700 font-semibold flex items-start gap-2">
              <AlertCircle className="w-4 h-4 shrink-0 mt-0.5" />
              <span>{error}</span>
            </div>
          )}

          <div>
            <label className="block font-bold text-slate-700 mb-1">
              مُعرّف الجهاز (Hardware ID) *
            </label>
            <input
              type="text"
              dir="ltr"
              value={hardwareId}
              onChange={(e) => setHardwareId(e.target.value)}
              placeholder="مثال: 64-char SHA-256 من شاشة التفعيل"
              className="w-full px-3.5 py-2.5 rounded-xl bg-slate-50 border border-slate-200 text-xs font-mono text-left text-slate-900 focus:outline-none focus:border-indigo-500 focus:bg-white"
            />
            <p className="text-[11px] text-slate-500 mt-1">
              اطلب من العميل الضغط على «نسخ معرف الجهاز» في شاشة التفعيل وإرساله لك.
            </p>
          </div>

          <div>
            <label className="block font-bold text-slate-700 mb-1">
              اسم الجهاز (اختياري)
            </label>
            <input
              type="text"
              value={deviceName}
              onChange={(e) => setDeviceName(e.target.value)}
              placeholder="مثال: كاشير الفرع الرئيسي"
              className="w-full px-3.5 py-2.5 rounded-xl bg-slate-50 border border-slate-200 text-xs text-slate-900 focus:outline-none focus:border-indigo-500 focus:bg-white"
            />
          </div>

          <div className="p-3.5 rounded-xl bg-indigo-50/70 border border-indigo-200 text-indigo-900 flex items-start gap-2 leading-relaxed">
            <ShieldCheck className="w-4 h-4 text-indigo-600 shrink-0 mt-0.5" />
            <span>
              سيتم توقيع الملف بـ <strong>RS256</strong> على كامل مدة الاشتراك (بدون الحاجة للإنترنت عند العميل) وتسجيل الجهاز في نفس سجل الترخيص لمتابعة موعد انتهائه.
            </span>
          </div>

          <div className="flex items-center justify-end gap-2 pt-3 border-t border-slate-100">
            <button
              type="button"
              onClick={onClose}
              className="px-4 py-2 rounded-xl bg-slate-100 hover:bg-slate-200 text-slate-700 font-bold"
            >
              إلغاء
            </button>
            <button
              type="submit"
              disabled={loading}
              className="flex items-center gap-2 px-5 py-2 rounded-xl bg-indigo-600 hover:bg-indigo-500 text-white font-bold shadow-xs disabled:opacity-60"
            >
              <Download className="w-4 h-4" />
              <span>{loading ? 'جاري التوقيع والتحميل...' : 'إصدار وتحميل الملف'}</span>
            </button>
          </div>
        </form>
      </div>
    </div>
  );
}
