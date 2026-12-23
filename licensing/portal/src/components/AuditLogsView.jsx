import React from 'react';
import { History, KeyRound, CheckCircle2, AlertTriangle, Download, Clock } from 'lucide-react';

const EVENT_META = {
  activate: { label: 'تفعيل جهاز جديد', icon: KeyRound, badge: 'bg-blue-50 text-blue-700 border-blue-200' },
  checkin: { label: 'تحديث دوري (Heartbeat)', icon: CheckCircle2, badge: 'bg-emerald-50 text-emerald-700 border-emerald-200' },
  reject: { label: 'رفض محاولة تحقق', icon: AlertTriangle, badge: 'bg-rose-50 text-rose-700 border-rose-200' },
  issue_offline_file: { label: 'إصدار ملف .madarlicense', icon: Download, badge: 'bg-indigo-50 text-indigo-700 border-indigo-200' },
  transfer: { label: 'نقل ترخيص', icon: KeyRound, badge: 'bg-amber-50 text-amber-800 border-amber-200' },
  suspended: { label: 'إيقاف ترخيص', icon: AlertTriangle, badge: 'bg-rose-50 text-rose-700 border-rose-200' },
};

export default function AuditLogsView({ events = [], loading }) {
  return (
    <div className="space-y-6">
      <div className="p-6 rounded-2xl bg-white border border-slate-200/90 shadow-xs flex items-center gap-3">
        <div className="p-3 rounded-xl bg-purple-50 text-purple-600 border border-purple-200/60">
          <History className="w-6 h-6" />
        </div>
        <div>
          <h2 className="text-base font-extrabold text-slate-900">
            سجل العمليات والتدقيق الأمني (Audit Logs — بيانات حية)
          </h2>
          <p className="text-xs text-slate-500 mt-0.5">
            توثيق زمني مباشر لكل عمليات التفعيل والمزامنة والرفض وتصدير ملفات الأوفلاين
          </p>
        </div>
      </div>

      <div className="rounded-2xl border border-slate-200/90 bg-white shadow-xs p-6">
        {loading ? (
          <div className="py-12 text-center text-slate-400 text-xs">جاري تحميل السجل...</div>
        ) : events.length === 0 ? (
          <div className="py-12 text-center text-slate-400">
            <History className="w-8 h-8 mx-auto mb-2 opacity-40" />
            <p className="text-xs font-semibold">لا توجد أحداث مسجلة حتى الآن</p>
          </div>
        ) : (
          <div className="space-y-4">
            {events.map((evt) => {
              const meta = EVENT_META[evt.event_type] || {
                label: evt.event_type,
                icon: History,
                badge: 'bg-slate-100 text-slate-700 border-slate-200',
              };
              const Icon = meta.icon;
              const payload = evt.payload || {};

              return (
                <div
                  key={evt.id}
                  className="flex items-start gap-4 pb-4 border-b border-slate-100 last:border-b-0 last:pb-0"
                >
                  <div className={`p-2.5 rounded-xl border mt-0.5 ${meta.badge}`}>
                    <Icon className="w-4 h-4" />
                  </div>

                  <div className="flex-1 space-y-1 min-w-0">
                    <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-1">
                      <div className="text-xs font-bold text-slate-900">
                        {meta.label}{' '}
                        {evt.licenses?.customer_name && (
                          <span className="text-blue-700">— {evt.licenses.customer_name}</span>
                        )}
                      </div>
                      <span className="text-[11px] text-slate-400 font-mono flex items-center gap-1 shrink-0">
                        <Clock className="w-3 h-3" />
                        {new Date(evt.created_at).toLocaleString('ar-EG')}
                      </span>
                    </div>

                    <div className="flex flex-wrap items-center gap-2 text-[11px] text-slate-600">
                      {evt.licenses?.license_key && (
                        <span className="font-mono bg-slate-100 px-1.5 py-0.5 rounded" dir="ltr">
                          {evt.licenses.license_key}
                        </span>
                      )}
                      {payload.device_name && <span>الجهاز: {payload.device_name}</span>}
                      {payload.reason && (
                        <span className="text-rose-700 font-bold bg-rose-50 px-2 py-0.5 rounded border border-rose-200">
                          {payload.reason}
                        </span>
                      )}
                      {payload.app_version && <span className="font-mono text-slate-500">v{payload.app_version}</span>}
                      {payload.ip && <span className="font-mono text-slate-400">IP: {payload.ip}</span>}
                    </div>
                  </div>
                </div>
              );
            })}
          </div>
        )}
      </div>
    </div>
  );
}
