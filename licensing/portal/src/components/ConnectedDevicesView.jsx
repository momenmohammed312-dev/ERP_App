import React, { useState } from 'react';
import { Laptop, Search } from 'lucide-react';

export default function ConnectedDevicesView({ devices = [], loading, onUnbindDevice }) {
  const [search, setSearch] = useState('');

  const filtered = devices.filter((d) => {
    const q = search.toLowerCase();
    const customerName = d.licenses?.customer_name || '';
    const licenseKey = d.licenses?.license_key || '';
    return (
      customerName.toLowerCase().includes(q) ||
      licenseKey.toLowerCase().includes(q) ||
      (d.device_name || '').toLowerCase().includes(q) ||
      (d.hardware_id || '').toLowerCase().includes(q) ||
      (d.machine_guid || '').toLowerCase().includes(q)
    );
  });

  return (
    <div className="space-y-6">
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 p-6 rounded-2xl bg-white border border-slate-200/90 shadow-xs">
        <div className="flex items-center gap-3">
          <div className="p-3 rounded-xl bg-blue-50 text-blue-600 border border-blue-200/60">
            <Laptop className="w-6 h-6" />
          </div>
          <div>
            <h2 className="text-base font-extrabold text-slate-900">
              الأجهزة والنقاط المعتمدة (بيانات حية)
            </h2>
            <p className="text-xs text-slate-500 mt-0.5">
              متابعة أجهزة العملاء المربوطة، الإصدار، آخر ظهور، وفك الارتباط عند تغيير الجهاز
            </p>
          </div>
        </div>

        <div className="relative sm:w-72">
          <Search className="w-4 h-4 text-slate-400 absolute right-3 top-1/2 -translate-y-1/2" />
          <input
            type="text"
            placeholder="بحث بالجهاز أو العميل..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            className="w-full pr-9 pl-3 py-2 rounded-xl bg-slate-50 border border-slate-200 text-xs focus:outline-none focus:border-blue-500 focus:bg-white"
          />
        </div>
      </div>

      <div className="rounded-2xl border border-slate-200/90 bg-white shadow-xs overflow-hidden">
        <div className="overflow-x-auto">
          <table className="w-full text-right text-xs">
            <thead>
              <tr className="border-b border-slate-100 bg-slate-50/70 text-[11px] font-bold text-slate-500">
                <th className="py-3.5 px-5">الجهاز والإصدار</th>
                <th className="py-3.5 px-5">العميل والمفتاح</th>
                <th className="py-3.5 px-5">مُعرّف العتاد</th>
                <th className="py-3.5 px-5">آخر ظهور و IP</th>
                <th className="py-3.5 px-5">الحالة</th>
                <th className="py-3.5 px-5 text-center">إجراء</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100">
              {loading ? (
                <tr>
                  <td colSpan="6" className="py-12 text-center text-slate-400">جاري تحميل الأجهزة...</td>
                </tr>
              ) : filtered.length === 0 ? (
                <tr>
                  <td colSpan="6" className="py-12 text-center text-slate-400">
                    <Laptop className="w-8 h-8 mx-auto mb-2 opacity-40" />
                    <p className="text-xs font-semibold">لا توجد أجهزة متصلة مسجلة حتى الآن</p>
                  </td>
                </tr>
              ) : (
                filtered.map((dev) => (
                  <tr key={dev.id} className="hover:bg-slate-50/80 transition-colors">
                    <td className="py-3.5 px-5">
                      <div className="font-bold text-slate-900 flex items-center gap-2">
                        <Laptop className="w-3.5 h-3.5 text-blue-600" />
                        <span>{dev.device_name || 'جهاز كاشير'}</span>
                      </div>
                      <div className="flex items-center gap-2 text-[10px] text-slate-500 mt-1">
                        <span>{dev.platform || '—'}</span>
                        {dev.app_version && <span className="font-mono bg-slate-100 px-1.5 py-0.5 rounded">v{dev.app_version}</span>}
                        {dev.flavor && <span className="bg-blue-50 text-blue-700 px-1.5 py-0.5 rounded font-bold">{dev.flavor}</span>}
                      </div>
                    </td>

                    <td className="py-3.5 px-5">
                      <div className="font-bold text-slate-800">{dev.licenses?.customer_name || '—'}</div>
                      <div className="text-[11px] font-mono text-blue-700 font-bold mt-0.5" dir="ltr">
                        {dev.licenses?.license_key || '—'}
                      </div>
                    </td>

                    <td className="py-3.5 px-5 font-mono text-[11px] text-slate-600">
                      <div title={dev.hardware_id || ''}>
                        HW: {dev.hardware_id ? `${dev.hardware_id.slice(0, 14)}…` : '—'}
                      </div>
                      <div className="text-[10px] text-slate-400" title={dev.machine_guid || ''}>
                        GUID: {dev.machine_guid ? `${dev.machine_guid.slice(0, 14)}…` : '—'}
                      </div>
                    </td>

                    <td className="py-3.5 px-5 text-[11px]">
                      <div className="text-slate-700">
                        {dev.last_seen ? new Date(dev.last_seen).toLocaleString('ar-EG') : '—'}
                      </div>
                      <div className="text-[10px] font-mono text-slate-400">{dev.last_ip || '—'}</div>
                    </td>

                    <td className="py-3.5 px-5">
                      <span className={`inline-flex items-center gap-1 text-[10px] font-bold px-2 py-0.5 rounded-full border ${
                        dev.status === 'active'
                          ? 'text-emerald-700 bg-emerald-50 border-emerald-200'
                          : 'text-rose-700 bg-rose-50 border-rose-200'
                      }`}>
                        <span className={`w-1.5 h-1.5 rounded-full ${dev.status === 'active' ? 'bg-emerald-500' : 'bg-rose-500'}`} />
                        {dev.status === 'active' ? 'معتمد' : dev.status}
                      </span>
                    </td>

                    <td className="py-3.5 px-5 text-center">
                      <button
                        onClick={() => onUnbindDevice(dev)}
                        className="px-2.5 py-1 rounded-lg text-rose-700 hover:bg-rose-50 border border-rose-200 text-[11px] font-bold"
                      >
                        فك الارتباط
                      </button>
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </div>
    </div>
  );
}
