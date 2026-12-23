import React from 'react';
import { AlertTriangle, Activity } from 'lucide-react';
import MonthlyBarChart from './MonthlyBarChart';
import IncomeAreaChart from './IncomeAreaChart';
import PlanDistributionCard from './PlanDistributionCard';
import { ERP_MODULES } from '../config/modules';

const EVENT_LABELS = {
  activate: { label: 'تفعيل جهاز جديد', badge: 'تفعيل', color: 'bg-blue-50 text-blue-700' },
  checkin: { label: 'تحديث دوري للترخيص', badge: 'Heartbeat', color: 'bg-emerald-50 text-emerald-700' },
  reject: { label: 'رفض محاولة تحقق', badge: 'مرفوض', color: 'bg-rose-50 text-rose-700' },
  issue_offline_file: { label: 'تصدير ملف .madarlicense', badge: 'أوفلاين', color: 'bg-indigo-50 text-indigo-700' },
};

export default function OverviewView({
  licenses = [],
  events = [],
  onOpenCreate,
  onGoToLicenses,
}) {
  const expiringSoon = licenses.filter((lic) => {
    if (!lic.expires_at || lic.status !== 'active') return false;
    const diffDays = Math.ceil((new Date(lic.expires_at) - new Date()) / 86400_000);
    return diffDays > 0 && diffDays <= 30;
  });

  const recentEvents = events.slice(0, 5);

  return (
    <div className="space-y-6">
      {expiringSoon.length > 0 && (
        <div className="p-4 rounded-2xl bg-amber-50 border border-amber-200 flex flex-col sm:flex-row sm:items-center justify-between gap-3 shadow-xs">
          <div className="flex items-center gap-3">
            <div className="p-2 rounded-xl bg-amber-100 text-amber-700 shrink-0">
              <AlertTriangle className="w-5 h-5" />
            </div>
            <div>
              <h4 className="text-xs font-bold text-slate-900">
                تنبيه: يوجد {expiringSoon.length} ترخيص ينتهي خلال 30 يوماً
              </h4>
              <p className="text-[11px] text-slate-600">
                يمكنك التمديد بنقرة واحدة من جدول التراخيص
              </p>
            </div>
          </div>
          <button
            onClick={onGoToLicenses}
            className="px-3.5 py-1.5 rounded-xl bg-amber-500 hover:bg-amber-600 text-white font-bold text-xs shrink-0"
          >
            عرض التراخيص
          </button>
        </div>
      )}

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <MonthlyBarChart licenses={licenses} />
        <IncomeAreaChart licenses={licenses} />
      </div>

      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
        <PlanDistributionCard licenses={licenses} />

        <div className="p-6 rounded-2xl bg-white border border-slate-200 shadow-xs flex flex-col justify-between">
          <div>
            <div className="flex items-center justify-between mb-4">
              <h3 className="text-sm font-bold text-slate-900">تفعيل الموديولات الإضافية</h3>
              <span className="text-[11px] font-bold text-blue-600 font-mono">
                {ERP_MODULES.length} موديول
              </span>
            </div>

            <div className="space-y-3 pt-1">
              {ERP_MODULES.filter((m) => m.category === 'addon').slice(0, 6).map((mod) => {
                const activeCount = licenses.filter(
                  (l) => l.status === 'active' && (l.features || []).includes(mod.id),
                ).length;
                const percent = licenses.length > 0 ? Math.round((activeCount / licenses.length) * 100) : 0;

                return (
                  <div key={mod.id} className="space-y-1">
                    <div className="flex justify-between text-xs gap-2">
                      <span className="font-semibold text-slate-700 text-[11px] truncate">{mod.name}</span>
                      <span className="font-mono text-slate-500 font-bold text-[11px] shrink-0">
                        {percent}% ({activeCount})
                      </span>
                    </div>
                    <div className="w-full h-1.5 rounded-full bg-slate-100 overflow-hidden">
                      <div
                        className="h-full rounded-full bg-[#1677FF] transition-all duration-500"
                        style={{ width: `${percent}%` }}
                      />
                    </div>
                  </div>
                );
              })}
            </div>
          </div>

          <div className="pt-3 border-t border-slate-100 text-[11px] text-slate-500 flex items-center justify-between mt-3">
            <span>بيانات فعلية من التراخيص</span>
            <span className="text-emerald-600 font-bold">مباشر</span>
          </div>
        </div>

        <div className="p-6 rounded-2xl bg-white border border-slate-200 shadow-xs flex flex-col justify-between">
          <div>
            <div className="flex items-center justify-between mb-4">
              <div className="flex items-center gap-2">
                <Activity className="w-4 h-4 text-blue-600" />
                <h3 className="text-sm font-bold text-slate-900">آخر الأحداث الحية</h3>
              </div>
              <span className="w-2 h-2 rounded-full bg-emerald-500" />
            </div>

            {recentEvents.length === 0 ? (
              <div className="py-8 text-center text-xs text-slate-400">
                لا توجد أحداث مسجلة بعد
              </div>
            ) : (
              <div className="space-y-2.5">
                {recentEvents.map((evt) => {
                  const meta = EVENT_LABELS[evt.event_type] || {
                    label: evt.event_type,
                    badge: 'حدث',
                    color: 'bg-slate-100 text-slate-700',
                  };
                  return (
                    <div
                      key={evt.id}
                      className="flex items-start justify-between gap-3 text-xs p-2 rounded-xl hover:bg-slate-50"
                    >
                      <div className="min-w-0">
                        <div className="font-bold text-slate-900 text-[11px] truncate">{meta.label}</div>
                        <div className="text-[10px] text-slate-500 truncate">
                          {evt.licenses?.customer_name || evt.licenses?.license_key || '—'}
                        </div>
                      </div>
                      <div className="text-left shrink-0">
                        <span className={`text-[10px] font-bold px-1.5 py-0.5 rounded ${meta.color}`}>
                          {meta.badge}
                        </span>
                        <div className="text-[9px] text-slate-400 mt-1 font-mono">
                          {new Date(evt.created_at).toLocaleDateString('ar-EG')}
                        </div>
                      </div>
                    </div>
                  );
                })}
              </div>
            )}
          </div>

          <div className="pt-3 border-t border-slate-100 flex items-center justify-between text-[11px]">
            <span className="text-slate-500">سجل مرتبط بـ Postgres</span>
            <button onClick={onOpenCreate} className="text-blue-600 hover:underline font-bold">
              + إصدار ترخيص
            </button>
          </div>
        </div>
      </div>
    </div>
  );
}
