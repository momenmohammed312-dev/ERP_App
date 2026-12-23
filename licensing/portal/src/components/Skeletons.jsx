import React from 'react';

function Bar({ className = '', delay = 0, style = {} }) {
  return (
    <div
      className={`skeleton-shimmer rounded-lg ${className}`}
      style={{ animationDelay: `${delay}ms`, ...style }}
    />
  );
}

export function StatsGridSkeleton() {
  return (
    <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4 mb-6">
      {[0, 1, 2, 3].map((idx) => (
        <div
          key={idx}
          className="p-5 rounded-2xl bg-white border border-slate-200/90 shadow-xs animate-card-reveal"
          style={{ animationDelay: `${idx * 60}ms` }}
        >
          <div className="flex items-center justify-between mb-4">
            <Bar className="h-3.5 w-28" delay={idx * 100} />
            <Bar className="h-8 w-8 rounded-xl" delay={idx * 100 + 60} />
          </div>
          <div className="flex items-baseline justify-between gap-2">
            <Bar className="h-8 w-16" delay={idx * 100 + 90} />
            <Bar className="h-5 w-24 rounded-full" delay={idx * 100 + 120} />
          </div>
        </div>
      ))}
    </div>
  );
}

export function LicenseTableSkeleton() {
  return (
    <div className="rounded-2xl border border-slate-200/90 bg-white shadow-xs overflow-hidden animate-card-reveal">
      {/* Toolbar skeleton */}
      <div className="p-4 sm:p-5 border-b border-slate-100 flex flex-col lg:flex-row lg:items-center justify-between gap-4">
        <div className="flex items-center gap-2 overflow-hidden">
          {[52, 60, 68, 70, 68, 66, 62].map((w, idx) => (
            <Bar key={idx} className="h-8 shrink-0" style={{ width: `${w}px` }} delay={idx * 50} />
          ))}
        </div>
        <div className="flex items-center gap-2">
          <Bar className="h-9 w-40 rounded-xl" delay={120} />
          <Bar className="h-9 w-36 rounded-xl" delay={180} />
        </div>
      </div>

      {/* Table rows skeleton */}
      <div className="divide-y divide-slate-100">
        <div className="grid grid-cols-6 gap-4 px-5 py-3.5 bg-slate-50/70">
          {[0, 1, 2, 3, 4, 5].map((i) => (
            <Bar key={i} className="h-3 w-20" delay={i * 40} />
          ))}
        </div>
        {[0, 1, 2, 3, 4, 5].map((row) => (
          <div
            key={row}
            className="grid grid-cols-6 gap-4 px-5 py-4 items-center"
          >
            <div className="space-y-1.5">
              <Bar className="h-3.5 w-32" delay={row * 80} />
              <Bar className="h-2.5 w-20" delay={row * 80 + 40} />
            </div>
            <Bar className="h-6 w-36 rounded-lg" delay={row * 80 + 60} />
            <div className="space-y-1.5">
              <Bar className="h-5 w-20 rounded-full" delay={row * 80 + 80} />
              <Bar className="h-2.5 w-16" delay={row * 80 + 100} />
            </div>
            <div className="space-y-1.5">
              <Bar className="h-3.5 w-24" delay={row * 80 + 100} />
              <Bar className="h-2 w-16 rounded-full" delay={row * 80 + 120} />
            </div>
            <Bar className="h-6 w-16 rounded-full" delay={row * 80 + 120} />
            <div className="flex items-center justify-center gap-1.5">
              <Bar className="h-7 w-7 rounded-lg" delay={row * 80 + 120} />
              <Bar className="h-7 w-7 rounded-lg" delay={row * 80 + 150} />
              <Bar className="h-7 w-7 rounded-lg" delay={row * 80 + 180} />
            </div>
          </div>
        ))}
      </div>
    </div>
  );
}

export function OverviewSkeleton() {
  const barHeights = [38, 64, 48, 82, 58, 72, 44, 88, 66, 52, 76, 60];
  return (
    <div className="space-y-6">
      {/* Top 2 charts */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <div className="p-6 rounded-2xl bg-white border border-slate-200 shadow-xs animate-card-reveal">
          <div className="flex items-center justify-between mb-6">
            <div className="space-y-2">
              <Bar className="h-4 w-36" />
              <Bar className="h-2.5 w-24" delay={60} />
            </div>
            <Bar className="h-7 w-20 rounded-xl" delay={100} />
          </div>
          <div className="h-48 flex items-end justify-between gap-2 px-1">
            {barHeights.map((h, i) => (
              <div
                key={i}
                className="flex-1 skeleton-shimmer rounded-t-lg"
                style={{ height: `${h}%`, animationDelay: `${i * 55}ms` }}
              />
            ))}
          </div>
        </div>

        <div
          className="p-6 rounded-2xl bg-white border border-slate-200 shadow-xs animate-card-reveal"
          style={{ animationDelay: '90ms' }}
        >
          <div className="flex items-center justify-between mb-6">
            <div className="space-y-2">
              <Bar className="h-4 w-40" delay={80} />
              <Bar className="h-2.5 w-28" delay={120} />
            </div>
            <Bar className="h-7 w-24 rounded-xl" delay={160} />
          </div>
          <div className="h-48 flex flex-col justify-end gap-3">
            <div className="w-full h-36 rounded-2xl skeleton-shimmer" style={{ animationDelay: '120ms' }} />
            <div className="flex justify-between gap-4">
              {[0, 1, 2, 3, 4, 5].map((i) => (
                <Bar key={i} className="h-2.5 flex-1" delay={i * 40} />
              ))}
            </div>
          </div>
        </div>
      </div>

      {/* Bottom 3 widgets */}
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
        {/* Donut card */}
        <div
          className="p-6 rounded-2xl bg-white border border-slate-200 shadow-xs animate-card-reveal"
          style={{ animationDelay: '140ms' }}
        >
          <Bar className="h-4 w-36 mb-6" />
          <div className="flex items-center justify-center my-4">
            <div className="w-32 h-32 rounded-full border-[14px] border-slate-100 skeleton-shimmer" />
          </div>
          <div className="grid grid-cols-2 gap-2 mt-4">
            {[0, 1, 2, 3].map((i) => (
              <Bar key={i} className="h-4 w-full" delay={i * 60} />
            ))}
          </div>
        </div>

        {/* Module bars card */}
        <div
          className="p-6 rounded-2xl bg-white border border-slate-200 shadow-xs animate-card-reveal"
          style={{ animationDelay: '190ms' }}
        >
          <div className="flex justify-between mb-5">
            <Bar className="h-4 w-36" />
            <Bar className="h-3.5 w-14" delay={50} />
          </div>
          <div className="space-y-3.5">
            {[0, 1, 2, 3, 4, 5].map((i) => (
              <div key={i} className="space-y-1.5">
                <div className="flex justify-between">
                  <Bar className="h-3 w-32" delay={i * 55} />
                  <Bar className="h-3 w-10" delay={i * 55 + 30} />
                </div>
                <Bar className="h-1.5 w-full rounded-full" delay={i * 55 + 60} />
              </div>
            ))}
          </div>
        </div>

        {/* Timeline card */}
        <div
          className="p-6 rounded-2xl bg-white border border-slate-200 shadow-xs animate-card-reveal"
          style={{ animationDelay: '240ms' }}
        >
          <Bar className="h-4 w-32 mb-5" />
          <div className="space-y-4">
            {[0, 1, 2, 3, 4].map((i) => (
              <div key={i} className="flex items-center gap-3">
                <Bar className="h-8 w-8 rounded-xl shrink-0" delay={i * 60} />
                <div className="flex-1 space-y-1.5">
                  <Bar className="h-3 w-3/4" delay={i * 60 + 30} />
                  <Bar className="h-2.5 w-1/2" delay={i * 60 + 60} />
                </div>
              </div>
            ))}
          </div>
        </div>
      </div>
    </div>
  );
}

export function TablePageSkeleton({ rows = 5 }) {
  return (
    <div className="space-y-6">
      <div className="p-6 rounded-2xl bg-white border border-slate-200/90 shadow-xs flex flex-col sm:flex-row sm:items-center justify-between gap-4 animate-card-reveal">
        <div className="flex items-center gap-3">
          <Bar className="h-12 w-12 rounded-xl shrink-0" />
          <div className="space-y-2">
            <Bar className="h-4 w-44" delay={40} />
            <Bar className="h-3 w-64 max-w-full" delay={80} />
          </div>
        </div>
        <Bar className="h-9 w-full sm:w-64 rounded-xl" delay={100} />
      </div>

      <div
        className="rounded-2xl border border-slate-200/90 bg-white shadow-xs overflow-hidden animate-card-reveal"
        style={{ animationDelay: '80ms' }}
      >
        <div className="divide-y divide-slate-100">
          {Array.from({ length: rows }).map((_, row) => (
            <div key={row} className="grid grid-cols-5 gap-4 px-5 py-4 items-center">
              <div className="space-y-1.5">
                <Bar className="h-3.5 w-28" delay={row * 70} />
                <Bar className="h-2.5 w-16" delay={row * 70 + 35} />
              </div>
              <Bar className="h-5 w-32" delay={row * 70 + 50} />
              <Bar className="h-3.5 w-24" delay={row * 70 + 70} />
              <Bar className="h-5 w-20 rounded-full" delay={row * 70 + 90} />
              <Bar className="h-7 w-20 rounded-xl mx-auto" delay={row * 70 + 110} />
            </div>
          ))}
        </div>
      </div>
    </div>
  );
}

export function AuditLogsSkeleton() {
  return (
    <div className="space-y-6">
      <div className="p-6 rounded-2xl bg-white border border-slate-200/90 shadow-xs flex items-center gap-3 animate-card-reveal">
        <Bar className="h-12 w-12 rounded-xl shrink-0" />
        <div className="space-y-2">
          <Bar className="h-4 w-56" delay={40} />
          <Bar className="h-3 w-72 max-w-full" delay={80} />
        </div>
      </div>

      <div
        className="rounded-2xl border border-slate-200/90 bg-white shadow-xs p-6 space-y-5 animate-card-reveal"
        style={{ animationDelay: '80ms' }}
      >
        {[0, 1, 2, 3, 4, 5].map((i) => (
          <div key={i} className="flex items-start gap-4 pb-4 border-b border-slate-100 last:border-b-0 last:pb-0">
            <Bar className="h-10 w-10 rounded-xl shrink-0" delay={i * 70} />
            <div className="flex-1 space-y-2">
              <div className="flex justify-between gap-4">
                <Bar className="h-3.5 w-48" delay={i * 70 + 30} />
                <Bar className="h-3 w-28" delay={i * 70 + 50} />
              </div>
              <div className="flex gap-2">
                <Bar className="h-5 w-32 rounded-md" delay={i * 70 + 70} />
                <Bar className="h-5 w-24 rounded-md" delay={i * 70 + 90} />
              </div>
            </div>
          </div>
        ))}
      </div>
    </div>
  );
}

export function ModulesCatalogSkeleton() {
  return (
    <div className="space-y-6">
      <div className="p-6 rounded-2xl bg-white border border-slate-200/90 shadow-xs flex items-center gap-3 animate-card-reveal">
        <Bar className="h-12 w-12 rounded-xl shrink-0" />
        <div className="space-y-2">
          <Bar className="h-4 w-48" delay={40} />
          <Bar className="h-3 w-72 max-w-full" delay={80} />
        </div>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
        {[0, 1, 2, 3, 4, 5].map((i) => (
          <div
            key={i}
            className="p-5 rounded-2xl bg-white border border-slate-200/90 shadow-xs space-y-3 animate-card-reveal"
            style={{ animationDelay: `${i * 55}ms` }}
          >
            <div className="flex items-center justify-between">
              <Bar className="h-4 w-32" delay={i * 60} />
              <Bar className="h-5 w-14 rounded-full" delay={i * 60 + 40} />
            </div>
            <Bar className="h-3 w-full" delay={i * 60 + 60} />
            <Bar className="h-3 w-3/4" delay={i * 60 + 80} />
            <Bar className="h-5 w-24 rounded-md" delay={i * 60 + 100} />
          </div>
        ))}
      </div>
    </div>
  );
}
