import React, { useState, useMemo } from 'react';

export default function IncomeAreaChart({ licenses = [] }) {
  const [metricType, setMetricType] = useState('revenue'); // 'revenue' | 'count'
  const [hoveredPoint, setHoveredPoint] = useState(null);

  // Aggregate real data for the last 6 months from licenses.created_at & price_paid
  const dataPoints = useMemo(() => {
    const now = new Date();
    const buckets = [];
    for (let i = 5; i >= 0; i--) {
      const d = new Date(now.getFullYear(), now.getMonth() - i, 1);
      const key = `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}`;
      const label = d.toLocaleDateString('ar-EG', { month: 'short' });
      buckets.push({ key, label, revenue: 0, count: 0 });
    }
    const map = new Map(buckets.map((b) => [b.key, b]));
    licenses.forEach((lic) => {
      if (!lic.created_at) return;
      const d = new Date(lic.created_at);
      const key = `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}`;
      const bucket = map.get(key);
      if (bucket) {
        bucket.count += 1;
        bucket.revenue += Number(lic.price_paid) || 0;
      }
    });
    return buckets;
  }, [licenses]);

  const totalRevenue = licenses.reduce((s, l) => s + (Number(l.price_paid) || 0), 0);
  const maxVal = Math.max(
    1,
    ...dataPoints.map((d) => (metricType === 'revenue' ? d.revenue : d.count)),
  );

  const width = 500;
  const height = 180;
  const paddingX = 20;
  const paddingY = 20;

  const coords = dataPoints.map((d, i) => {
    const val = metricType === 'revenue' ? d.revenue : d.count;
    const x = paddingX + (i / (dataPoints.length - 1)) * (width - 2 * paddingX);
    const y = height - paddingY - (val / maxVal) * (height - 2 * paddingY);
    return { ...d, x, y, val };
  });

  const pathD = coords.reduce((acc, pt, i, arr) => {
    if (i === 0) return `M ${pt.x} ${pt.y}`;
    const prev = arr[i - 1];
    const cp1x = prev.x + (pt.x - prev.x) / 2;
    return `${acc} C ${cp1x} ${prev.y}, ${cp1x} ${pt.y}, ${pt.x} ${pt.y}`;
  }, '');

  const areaD = `${pathD} L ${coords[coords.length - 1].x} ${height} L ${coords[0].x} ${height} Z`;

  return (
    <div className="p-6 rounded-2xl bg-white border border-slate-200 shadow-xs flex flex-col justify-between">
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 mb-5">
        <div>
          <h3 className="text-sm font-bold text-slate-900">الإيرادات والاشتراكات الفعلية (آخر 6 أشهر)</h3>
          <p className="text-xs text-slate-500 mt-0.5">محسوبة مباشرة من قاعدة بيانات التراخيص</p>
        </div>

        <div className="flex items-center gap-1 bg-slate-100 p-1 rounded-xl border border-slate-200/80 self-start sm:self-auto">
          <button
            onClick={() => setMetricType('revenue')}
            className={`px-3 py-1 rounded-lg text-xs font-bold ${
              metricType === 'revenue' ? 'bg-white text-blue-600 shadow-xs' : 'text-slate-600'
            }`}
          >
            الإيرادات
          </button>
          <button
            onClick={() => setMetricType('count')}
            className={`px-3 py-1 rounded-lg text-xs font-bold ${
              metricType === 'count' ? 'bg-white text-blue-600 shadow-xs' : 'text-slate-600'
            }`}
          >
            عدد التراخيص
          </button>
        </div>
      </div>

      <div className="flex items-baseline gap-3 mb-3">
        <div className="text-2xl font-black text-slate-900 font-mono tracking-tight">
          {metricType === 'revenue'
            ? `${totalRevenue.toLocaleString('en-US')} ج.م`
            : `${licenses.length} ترخيص`}
        </div>
        <span className="text-xs font-bold text-emerald-700 bg-emerald-50 px-2 py-0.5 rounded-full border border-emerald-200">
          بيانات حية 100%
        </span>
      </div>

      <div className="relative w-full h-44">
        <svg viewBox={`0 0 ${width} ${height}`} className="w-full h-full overflow-visible" preserveAspectRatio="none">
          <defs>
            <linearGradient id="madarAreaGradient" x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" stopColor="#1677FF" stopOpacity="0.26" />
              <stop offset="100%" stopColor="#1677FF" stopOpacity="0" />
            </linearGradient>
          </defs>
          <line x1={0} y1={height * 0.25} x2={width} y2={height * 0.25} stroke="#E2E8F0" strokeDasharray="3 3" />
          <line x1={0} y1={height * 0.55} x2={width} y2={height * 0.55} stroke="#E2E8F0" strokeDasharray="3 3" />
          <line x1={0} y1={height * 0.85} x2={width} y2={height * 0.85} stroke="#E2E8F0" strokeDasharray="3 3" />
          <path d={areaD} fill="url(#madarAreaGradient)" />
          <path d={pathD} fill="none" stroke="#1677FF" strokeWidth="2.75" strokeLinecap="round" />
          {coords.map((pt, i) => (
            <circle
              key={i}
              cx={pt.x}
              cy={pt.y}
              r={hoveredPoint?.key === pt.key ? '6' : '3.5'}
              fill="#FFFFFF"
              stroke="#1677FF"
              strokeWidth={hoveredPoint?.key === pt.key ? '3' : '2'}
              className="cursor-pointer transition-all"
              onMouseEnter={() => setHoveredPoint(pt)}
              onMouseLeave={() => setHoveredPoint(null)}
            />
          ))}
        </svg>

        {hoveredPoint && (
          <div
            className="absolute z-30 pointer-events-none bg-slate-900 text-white text-[11px] font-mono px-2.5 py-1.5 rounded-lg shadow-xl"
            style={{
              left: `${(hoveredPoint.x / width) * 100}%`,
              top: `${(hoveredPoint.y / height) * 100 - 20}%`,
              transform: 'translate(-50%, -100%)',
            }}
          >
            <div className="font-bold text-slate-300">{hoveredPoint.label}</div>
            <div className="text-blue-300 font-extrabold">
              {metricType === 'revenue'
                ? `${hoveredPoint.val.toLocaleString('en-US')} ج.م`
                : `${hoveredPoint.val} ترخيص`}
            </div>
          </div>
        )}
      </div>

      <div className="flex justify-between text-[10px] text-slate-400 mt-2 px-2 font-medium">
        {dataPoints.map((d) => (
          <span key={d.key}>{d.label}</span>
        ))}
      </div>
    </div>
  );
}
