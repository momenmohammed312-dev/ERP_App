import React, { useState, useMemo } from 'react';
import { TrendingUp } from 'lucide-react';

export default function MonthlyBarChart({ licenses = [] }) {
  const [viewMode, setViewMode] = useState('month'); // 'month' | 'week'
  const [hoveredIndex, setHoveredIndex] = useState(null);

  const monthData = useMemo(() => {
    const now = new Date();
    const buckets = [];
    for (let i = 5; i >= 0; i--) {
      const d = new Date(now.getFullYear(), now.getMonth() - i, 1);
      const key = `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}`;
      const label = d.toLocaleDateString('ar-EG', { month: 'short' });
      buckets.push({ key, label, count: 0 });
    }
    const map = new Map(buckets.map((b) => [b.key, b]));
    licenses.forEach((l) => {
      if (!l.created_at) return;
      const d = new Date(l.created_at);
      const key = `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}`;
      const b = map.get(key);
      if (b) b.count += 1;
    });
    return buckets;
  }, [licenses]);

  const weekData = useMemo(() => {
    const buckets = [];
    const now = new Date();
    for (let i = 6; i >= 0; i--) {
      const d = new Date(now.getFullYear(), now.getMonth(), now.getDate() - i);
      const key = d.toISOString().slice(0, 10);
      const label = d.toLocaleDateString('ar-EG', { weekday: 'short' });
      buckets.push({ key, label, count: 0 });
    }
    const map = new Map(buckets.map((b) => [b.key, b]));
    licenses.forEach((l) => {
      if (!l.created_at) return;
      const key = new Date(l.created_at).toISOString().slice(0, 10);
      const b = map.get(key);
      if (b) b.count += 1;
    });
    return buckets;
  }, [licenses]);

  const currentData = viewMode === 'month' ? monthData : weekData;
  const totalInRange = currentData.reduce((s, item) => s + item.count, 0);
  const maxVal = Math.max(...currentData.map((d) => d.count), 1);

  return (
    <div className="p-6 rounded-2xl bg-white border border-slate-200 shadow-xs flex flex-col justify-between">
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 mb-6">
        <div>
          <h3 className="text-sm font-bold text-slate-900">حركة إصدار التراخيص الفعلية</h3>
          <p className="text-xs text-slate-500 mt-0.5">التراخيص المسجلة من قاعدة البيانات</p>
        </div>

        <div className="flex items-center gap-1 bg-slate-100 p-1 rounded-xl border border-slate-200/80 self-start sm:self-auto">
          <button
            onClick={() => setViewMode('month')}
            className={`px-3 py-1 rounded-lg text-xs font-bold ${
              viewMode === 'month' ? 'bg-white text-blue-600 shadow-xs' : 'text-slate-600'
            }`}
          >
            آخر 6 أشهر
          </button>
          <button
            onClick={() => setViewMode('week')}
            className={`px-3 py-1 rounded-lg text-xs font-bold ${
              viewMode === 'week' ? 'bg-white text-blue-600 shadow-xs' : 'text-slate-600'
            }`}
          >
            آخر 7 أيام
          </button>
        </div>
      </div>

      <div className="flex items-baseline gap-3 mb-4">
        <div className="text-2xl font-black text-slate-900 font-mono tracking-tight">
          {totalInRange} ترخيص
        </div>
        <div className="flex items-center gap-1 text-xs font-bold text-emerald-700 bg-emerald-50 px-2 py-0.5 rounded-full border border-emerald-200">
          <TrendingUp className="w-3.5 h-3.5" />
          <span>إجمالي المسجل: {licenses.length}</span>
        </div>
      </div>

      <div className="relative pt-6 pb-2">
        <div className="absolute inset-0 flex flex-col justify-between pointer-events-none opacity-40">
          <div className="border-b border-dashed border-slate-200 w-full" />
          <div className="border-b border-dashed border-slate-200 w-full" />
          <div className="border-b border-dashed border-slate-200 w-full" />
        </div>

        <div className="relative flex items-end justify-between gap-2 sm:gap-3 h-44 px-2">
          {currentData.map((item, idx) => {
            const barHeightPct = item.count > 0 ? Math.max(8, Math.round((item.count / maxVal) * 100)) : 2;
            const isHovered = hoveredIndex === idx;

            return (
              <div
                key={item.key}
                className="flex-1 flex flex-col items-center group relative cursor-pointer"
                onMouseEnter={() => setHoveredIndex(idx)}
                onMouseLeave={() => setHoveredIndex(null)}
              >
                {isHovered && (
                  <div className="absolute -top-11 z-20 bg-slate-900 text-white text-[11px] font-mono px-2 py-1 rounded-md shadow-lg whitespace-nowrap">
                    {item.label}: <strong className="text-blue-300">{item.count} ترخيص</strong>
                  </div>
                )}

                <div className="w-full max-w-[32px] bg-slate-100 rounded-t-md overflow-hidden flex items-end justify-center h-full">
                  <div
                    className={`w-full rounded-t-md transition-all duration-300 ${
                      item.count === 0 ? 'bg-slate-200' : isHovered ? 'bg-blue-700' : 'bg-[#1677FF]'
                    }`}
                    style={{ height: `${barHeightPct}%` }}
                  />
                </div>

                <span className={`text-[10px] mt-2 font-medium truncate ${isHovered ? 'text-blue-700 font-bold' : 'text-slate-500'}`}>
                  {item.label}
                </span>
              </div>
            );
          })}
        </div>
      </div>

      <div className="pt-4 border-t border-slate-100 mt-2 flex items-center justify-between text-xs text-slate-500">
        <span>إحصاءات حية من Supabase</span>
        <span className="text-[11px] font-mono text-slate-400">تحديث فوري</span>
      </div>
    </div>
  );
}
