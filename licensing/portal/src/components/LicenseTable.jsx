import React, { useState } from 'react';
import {
  Search, Copy, Check, Laptop, Clock, Edit2, Trash2, Sparkles,
  Layers, Download, CalendarPlus, Wifi, WifiOff,
} from 'lucide-react';
import { ERP_MODULES, APP_FLAVORS } from '../config/modules';

function getDaysRemaining(expiryDate) {
  if (!expiryDate) return null;
  const diff = new Date(expiryDate) - new Date();
  return Math.ceil(diff / 86400_000);
}

function getRemainingInfo(lic) {
  if (!lic.expires_at && Number(lic.duration_minutes) > 0) {
    const mins = Number(lic.duration_minutes);
    const isSubDay = mins < 1440;
    return {
      isPendingActivation: true,
      isLifetime: false,
      isExpired: false,
      days: Math.ceil(mins / 1440),
      isSubDay,
      label: isSubDay
        ? `بانتظار التفعيل (${mins} د)`
        : `بانتظار التفعيل (${Math.round(mins / 1440)} يوم)`,
      subText: 'يبدأ العد عند أول تفعيل',
    };
  }
  const expiryDate = lic.expires_at;
  if (!expiryDate) {
    return { isPendingActivation: false, isLifetime: true, isExpired: false, days: null, isSubDay: false, label: 'دائم', subText: null };
  }
  const exp = new Date(expiryDate);
  const diffMs = exp - new Date();
  const days = Math.ceil(diffMs / 86400_000);
  if (days > 3000) {
    return { isPendingActivation: false, isLifetime: true, isExpired: false, days, isSubDay: false, label: 'دائم', subText: null };
  }
  if (diffMs <= 0) {
    const absMs = Math.abs(diffMs);
    if (absMs < 86400_000) {
      const mins = Math.max(1, Math.floor(absMs / 60_000));
      return {
        isPendingActivation: false,
        isLifetime: false,
        isExpired: true,
        days: 0,
        isSubDay: true,
        label: `منتهي (${mins} د)`,
        subText: exp.toLocaleTimeString('ar-EG', { hour: '2-digit', minute: '2-digit' }),
      };
    }
    return {
      isPendingActivation: false,
      isLifetime: false,
      isExpired: true,
      days,
      isSubDay: false,
      label: `منتهي (${Math.abs(days)} ي)`,
      subText: exp.toLocaleDateString('ar-EG'),
    };
  }
  if (diffMs < 86400_000) {
    const mins = Math.floor(diffMs / 60_000);
    return {
      isPendingActivation: false,
      isLifetime: false,
      isExpired: false,
      days: 1,
      isSubDay: true,
      label: mins < 1 ? 'متبقي < 1 د' : `متبقي ${mins} د`,
      subText: exp.toLocaleTimeString('ar-EG', { hour: '2-digit', minute: '2-digit' }),
    };
  }
  return {
    isPendingActivation: false,
    isLifetime: false,
    isExpired: false,
    days,
    isSubDay: false,
    label: `متبقي ${days} يوم`,
    subText: exp.toLocaleDateString('ar-EG'),
  };
}

function formatLastSeen(iso) {
  if (!iso) return 'لم يتصل بعد';
  const diffMs = Date.now() - new Date(iso).getTime();
  const mins = Math.floor(diffMs / 60000);
  if (mins < 2) return 'الآن';
  if (mins < 60) return `منذ ${mins} د`;
  const hrs = Math.floor(mins / 60);
  if (hrs < 24) return `منذ ${hrs} س`;
  const days = Math.floor(hrs / 24);
  if (days < 30) return `منذ ${days} يوم`;
  return new Date(iso).toLocaleDateString('ar-EG');
}

export default function LicenseTable({
  licenses,
  onEdit,
  onManageDevices,
  onToggleStatus,
  onDelete,
  onExtend,
  onExportOffline,
  onCopyKey,
  searchQuery,
  setSearchQuery,
}) {
  const [filter, setFilter] = useState('all');
  const [selectedModuleFilter, setSelectedModuleFilter] = useState('all');
  const [copiedKey, setCopiedKey] = useState(null);

  const handleCopy = (key) => {
    navigator.clipboard.writeText(key);
    setCopiedKey(key);
    onCopyKey(key);
    setTimeout(() => setCopiedKey(null), 2000);
  };

  const filteredLicenses = licenses.filter((lic) => {
    const query = (searchQuery || '').toLowerCase();
    const name = lic.customer_name || '';
    const phone = lic.phone || '';
    const matchesSearch =
      name.toLowerCase().includes(query) ||
      (lic.license_key || '').toLowerCase().includes(query) ||
      phone.includes(query) ||
      (lic.notes || '').toLowerCase().includes(query);

    const info = getRemainingInfo(lic);
    const days = info.days;
    const isLifetime = info.isLifetime;
    const isExpired = info.isExpired;
    const isSuspended = lic.status !== 'active';

    let matchesStatus = true;
    if (filter === 'active') matchesStatus = !isSuspended && !isExpired;
    else if (filter === 'exp7') matchesStatus = !isSuspended && !isLifetime && !info.isPendingActivation && days > 0 && days <= 7;
    else if (filter === 'exp30') matchesStatus = !isSuspended && !isLifetime && !info.isPendingActivation && days > 0 && days <= 30;
    else if (filter === 'suspended') matchesStatus = isSuspended;
    else if (filter === 'expired') matchesStatus = isExpired;
    else if (filter === 'offline') matchesStatus = lic.license_mode === 'offline_file';

    let matchesModule = true;
    if (selectedModuleFilter !== 'all') {
      matchesModule = (lic.features || []).includes(selectedModuleFilter);
    }

    return matchesSearch && matchesStatus && matchesModule;
  });

  const tabs = [
    { id: 'all', label: 'الكل' },
    { id: 'active', label: 'النشطة' },
    { id: 'exp7', label: '≤ 7 أيام' },
    { id: 'exp30', label: '≤ 30 يوم' },
    { id: 'expired', label: 'المنتهية' },
    { id: 'suspended', label: 'الموقوفة' },
    { id: 'offline', label: 'أوفلاين' },
  ];

  return (
    <div className="rounded-2xl border border-slate-200/90 bg-white shadow-xs overflow-hidden">
      {/* Toolbar */}
      <div className="p-4 sm:p-5 border-b border-slate-100 flex flex-col lg:flex-row lg:items-center justify-between gap-4">
        <div className="flex items-center gap-1 p-1 rounded-xl bg-slate-100/80 border border-slate-200/60 text-xs overflow-x-auto">
          {tabs.map((tab) => (
            <button
              key={tab.id}
              onClick={() => setFilter(tab.id)}
              className={`px-3 py-1.5 rounded-lg font-bold transition-all whitespace-nowrap ${
                filter === tab.id
                  ? 'bg-white text-blue-700 shadow-xs'
                  : 'text-slate-600 hover:text-slate-900'
              }`}
            >
              {tab.label}
            </button>
          ))}
        </div>

        <div className="flex flex-col sm:flex-row items-stretch sm:items-center gap-2.5">
          <select
            value={selectedModuleFilter}
            onChange={(e) => setSelectedModuleFilter(e.target.value)}
            className="w-full sm:w-auto px-3.5 py-2 rounded-xl bg-slate-50 border border-slate-200 text-xs font-semibold text-slate-700 focus:outline-none focus:border-blue-500 focus:bg-white"
          >
            <option value="all">تصفية بحسب الموديول (الكل)</option>
            {ERP_MODULES.map((m) => (
              <option key={m.id} value={m.id}>
                {m.name} ({m.category === 'addon' ? 'إضافي' : 'أساسي'})
              </option>
            ))}
          </select>

          <div className="relative sm:w-60">
            <Search className="w-3.5 h-3.5 text-slate-400 absolute right-3 top-1/2 -translate-y-1/2" />
            <input
              type="text"
              placeholder="بحث في الجدول..."
              value={searchQuery}
              onChange={(e) => setSearchQuery(e.target.value)}
              className="w-full pr-9 pl-3 py-2 rounded-xl bg-slate-50 border border-slate-200 text-xs text-slate-900 placeholder-slate-400 focus:outline-none focus:border-blue-500 focus:bg-white"
            />
          </div>
        </div>
      </div>

      {/* Table */}
      <div className="overflow-x-auto">
        <table className="w-full text-right text-xs">
          <thead>
            <tr className="border-b border-slate-100 bg-slate-50/70 text-[11px] font-bold text-slate-500">
              <th className="py-3.5 px-4">العميل / النسخة</th>
              <th className="py-3.5 px-4">مفتاح الترخيص</th>
              <th className="py-3.5 px-4">المدة المتبقية</th>
              <th className="py-3.5 px-4">آخر اتصال</th>
              <th className="py-3.5 px-4">الموديولات</th>
              <th className="py-3.5 px-4">الأجهزة / المستخدمين</th>
              <th className="py-3.5 px-4">الحالة</th>
              <th className="py-3.5 px-4 text-center">إجراءات</th>
            </tr>
          </thead>
          <tbody className="divide-y divide-slate-100">
            {filteredLicenses.length === 0 ? (
              <tr>
                <td colSpan="8" className="py-12 text-center text-slate-400">
                  <Layers className="w-8 h-8 mx-auto mb-2 opacity-40" />
                  <p className="text-xs font-semibold">لا توجد تراخيص تطابق البحث الحالي</p>
                </td>
              </tr>
            ) : (
              filteredLicenses.map((lic) => {
                const remaining = getRemainingInfo(lic);
                const days = remaining.days;
                const isLifetime = remaining.isLifetime;
                const isExpired = remaining.isExpired;
                const isSuspended = lic.status !== 'active';
                const isOffline = lic.license_mode === 'offline_file';
                const flavorObj = APP_FLAVORS.find((f) => f.id === lic.flavor);
                const featuresList = lic.features || [];

                const daysBadgeClass = isLifetime
                  ? 'text-purple-700 bg-purple-50 border-purple-200'
                  : remaining.isPendingActivation
                    ? 'text-sky-700 bg-sky-50 border-sky-200'
                    : isExpired
                      ? 'text-rose-700 bg-rose-50 border-rose-200'
                      : remaining.isSubDay || days <= 7
                        ? 'text-rose-700 bg-rose-50 border-rose-200'
                        : days <= 30
                          ? 'text-amber-800 bg-amber-50 border-amber-200'
                          : 'text-emerald-700 bg-emerald-50 border-emerald-200';

                return (
                  <tr key={lic.id} className="hover:bg-slate-50/80 transition-colors">
                    {/* Customer & Flavor */}
                    <td className="py-3.5 px-4">
                      <div className="font-bold text-slate-900">{lic.customer_name}</div>
                      <div className="text-[11px] text-slate-500 font-mono mt-0.5">
                        {lic.phone || '—'}
                      </div>
                      <div className="flex flex-wrap items-center gap-1 mt-1">
                        <span className="text-[10px] font-bold px-1.5 py-0.5 rounded bg-slate-100 text-slate-600">
                          {flavorObj?.name.split(' ')[0] || lic.flavor}
                        </span>
                        <span
                          className={`inline-flex items-center gap-1 text-[10px] font-bold px-1.5 py-0.5 rounded ${
                            isOffline
                              ? 'bg-indigo-50 text-indigo-700'
                              : 'bg-sky-50 text-sky-700'
                          }`}
                        >
                          {isOffline ? <WifiOff className="w-2.5 h-2.5" /> : <Wifi className="w-2.5 h-2.5" />}
                          {isOffline ? 'أوفلاين' : 'أونلاين'}
                        </span>
                      </div>
                    </td>

                    {/* Key */}
                    <td className="py-3.5 px-4">
                      <div className="flex items-center gap-1">
                        <span dir="ltr" className="font-mono text-[11px] bg-slate-50 text-blue-800 px-2 py-1 rounded-lg border border-blue-200 select-all font-bold">
                          {lic.license_key}
                        </span>
                        <button
                          onClick={() => handleCopy(lic.license_key)}
                          className="p-1 rounded-md text-slate-400 hover:text-slate-700 hover:bg-slate-100"
                          title="نسخ المفتاح"
                        >
                          {copiedKey === lic.license_key ? (
                            <Check className="w-3.5 h-3.5 text-emerald-600" />
                          ) : (
                            <Copy className="w-3.5 h-3.5" />
                          )}
                        </button>
                      </div>
                      {Number(lic.price_paid) > 0 && (
                        <div className="text-[10px] text-slate-400 font-mono mt-1">
                          {Number(lic.price_paid).toLocaleString('en-US')} {lic.currency || 'EGP'}
                        </div>
                      )}
                    </td>

                    {/* Days Remaining */}
                    <td className="py-3.5 px-4">
                      <div className="font-bold text-slate-800 text-[11px]">
                        {lic.plan === 'trial' ? 'تجريبي' :
                          lic.plan === 'basic' ? 'أساسي' :
                            lic.plan === 'standard' ? 'قياسي' :
                              lic.plan === 'monthly' ? 'شهري' :
                                lic.plan === 'yearly' ? 'سنوي' : 'مدى الحياة'}
                      </div>
                      <div className="mt-1">
                        <span className={`inline-flex items-center gap-1 text-[10px] font-bold px-2 py-0.5 rounded-full border ${daysBadgeClass}`}>
                          {isLifetime ? (
                            <><Sparkles className="w-2.5 h-2.5" /> {remaining.label}</>
                          ) : (
                            <><Clock className="w-2.5 h-2.5" /> {remaining.label}</>
                          )}
                        </span>
                      </div>
                      {remaining.subText && !isLifetime && (
                        <div className="text-[10px] text-slate-400 font-mono mt-0.5">
                          {remaining.subText}
                        </div>
                      )}
                    </td>

                    {/* Last Seen */}
                    <td className="py-3.5 px-4 text-[11px] text-slate-600 whitespace-nowrap">
                      {formatLastSeen(lic.last_seen)}
                    </td>

                    {/* Modules */}
                    <td className="py-3.5 px-4">
                      <div className="flex flex-wrap gap-1 items-center max-w-[170px]">
                        <span className="text-[10px] font-bold px-2 py-0.5 rounded-md bg-blue-50 text-blue-700 border border-blue-200">
                          {featuresList.length} / {ERP_MODULES.length} موديول
                        </span>
                        <button
                          onClick={() => onEdit(lic)}
                          className="text-[10px] text-blue-600 hover:underline font-bold"
                        >
                          تعديل
                        </button>
                      </div>
                    </td>

                    {/* Devices / Max Users */}
                    <td className="py-3.5 px-4">
                      <button
                        onClick={() => onManageDevices(lic)}
                        className="flex items-center gap-1.5 text-[11px] text-slate-700 hover:text-blue-600 bg-slate-50 hover:bg-slate-100 px-2.5 py-1 rounded-lg border border-slate-200"
                        title="عرض وإدارة أجهزة العميل"
                      >
                        <Laptop className="w-3.5 h-3.5 text-blue-600" />
                        <span className="font-mono font-bold">{lic.bound_devices_count || 0}/{lic.max_devices || 1}</span>
                      </button>
                      <div className="text-[10px] text-slate-400 mt-1">
                        حتى {lic.max_users || 3} مستخدم
                      </div>
                    </td>

                    {/* Status Toggle */}
                    <td className="py-3.5 px-4">
                      <button
                        onClick={() => onToggleStatus(lic)}
                        className={`inline-flex items-center gap-1.5 text-[11px] font-bold px-2.5 py-1 rounded-full border transition-all ${
                          isSuspended
                            ? 'bg-rose-50 text-rose-700 border-rose-200 hover:bg-rose-100'
                            : isExpired
                              ? 'bg-amber-50 text-amber-700 border-amber-200'
                              : 'bg-emerald-50 text-emerald-700 border-emerald-200 hover:bg-emerald-100'
                        }`}
                        title={isSuspended ? 'انقر لإعادة فتح الترخيص' : 'انقر لإيقاف الترخيص'}
                      >
                        <span className={`w-1.5 h-1.5 rounded-full ${isSuspended ? 'bg-rose-500' : isExpired ? 'bg-amber-500' : 'bg-emerald-500'}`} />
                        <span>{isSuspended ? 'موقوف' : isExpired ? 'منتهي' : 'نشط'}</span>
                      </button>
                      {isSuspended && lic.suspended_reason && (
                        <div className="text-[10px] text-rose-600 mt-0.5 max-w-[130px] truncate" title={lic.suspended_reason}>
                          {lic.suspended_reason}
                        </div>
                      )}
                    </td>

                    {/* Quick Actions */}
                    <td className="py-3.5 px-4 text-center">
                      <div className="flex items-center justify-center gap-1">
                        <button
                          onClick={() => onExtend(lic, 30)}
                          className="p-1.5 rounded-lg text-emerald-700 hover:bg-emerald-50 border border-transparent hover:border-emerald-200"
                          title="تمديد +30 يوم"
                        >
                          <CalendarPlus className="w-3.5 h-3.5" />
                        </button>
                        <button
                          onClick={() => onExportOffline(lic)}
                          className="p-1.5 rounded-lg text-indigo-700 hover:bg-indigo-50 border border-transparent hover:border-indigo-200"
                          title="تصدير ملف .madarlicense أوفلاين"
                        >
                          <Download className="w-3.5 h-3.5" />
                        </button>
                        <button
                          onClick={() => onEdit(lic)}
                          className="p-1.5 rounded-lg text-slate-500 hover:text-blue-600 hover:bg-slate-100"
                          title="تعديل"
                        >
                          <Edit2 className="w-3.5 h-3.5" />
                        </button>
                        <button
                          onClick={() => onDelete(lic)}
                          className="p-1.5 rounded-lg text-slate-500 hover:text-rose-600 hover:bg-rose-50"
                          title="حذف"
                        >
                          <Trash2 className="w-3.5 h-3.5" />
                        </button>
                      </div>
                    </td>
                  </tr>
                );
              })
            )}
          </tbody>
        </table>
      </div>
    </div>
  );
}
