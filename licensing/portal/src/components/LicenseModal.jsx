import React, { useState, useEffect } from 'react';
import { X, KeyRound, Sparkles, Check, Layers } from 'lucide-react';
import { ERP_MODULES, LICENSE_PLANS, APP_FLAVORS, LICENSE_MODES } from '../config/modules';
import { api } from '../services/api';

export default function LicenseModal({ isOpen, onClose, onSave, editingLicense, trialPrefill }) {
  const [formData, setFormData] = useState({
    customer_name: '',
    phone: '',
    license_key: '',
    plan: 'yearly',
    flavor: 'base',
    license_mode: 'online',
    lease_days: 30,
    expires_at: '',
    max_devices: 1,
    max_users: 5,
    price_paid: 0,
    currency: 'EGP',
    status: 'active',
    suspended_reason: '',
    features: [],
    notes: '',
  });

  const [errors, setErrors] = useState({});
  const [quickMinutes, setQuickMinutes] = useState(null);
  const [expiryMode, setExpiryMode] = useState('on_activation');
  const [durationDays, setDurationDays] = useState(365);

  useEffect(() => {
    if (!isOpen) return;
    if (editingLicense) {
      const hasFixedExpiry = Boolean(editingLicense.expires_at);
      const mins = Number(editingLicense.duration_minutes) || 0;
      if (!hasFixedExpiry && mins > 0 && mins < 1440) {
        setQuickMinutes(mins);
        setExpiryMode('on_activation');
        setDurationDays(1);
      } else if (!hasFixedExpiry && mins >= 1440) {
        setQuickMinutes(null);
        setExpiryMode('on_activation');
        setDurationDays(Math.max(1, Math.round(mins / 1440)));
      } else {
        setQuickMinutes(null);
        setExpiryMode(hasFixedExpiry ? 'fixed_date' : 'on_activation');
        setDurationDays(365);
      }
      setFormData({
        customer_name: editingLicense.customer_name || '',
        phone: editingLicense.phone || '',
        license_key: editingLicense.license_key || '',
        plan: editingLicense.plan || 'yearly',
        flavor: editingLicense.flavor || 'base',
        license_mode: editingLicense.license_mode || 'online',
        lease_days: editingLicense.lease_days ?? 30,
        expires_at: editingLicense.expires_at ? editingLicense.expires_at.split('T')[0] : '',
        max_devices: editingLicense.max_devices || 1,
        max_users: editingLicense.max_users || 3,
        price_paid: editingLicense.price_paid || 0,
        currency: editingLicense.currency || 'EGP',
        status: editingLicense.status || 'active',
        suspended_reason: editingLicense.suspended_reason || '',
        features: Array.isArray(editingLicense.features) ? editingLicense.features : [],
        notes: editingLicense.notes || '',
      });
    } else {
      setQuickMinutes(null);
      setExpiryMode('on_activation');
      setDurationDays(365);
      const defaultExpiry = new Date();
      defaultExpiry.setDate(defaultExpiry.getDate() + 365);

      setFormData({
        customer_name: trialPrefill?.device_name || '',
        phone: '',
        license_key: api.generateRandomKey('POS'),
        plan: 'yearly',
        flavor: trialPrefill?.flavor || 'base',
        license_mode: 'online',
        lease_days: 30,
        expires_at: defaultExpiry.toISOString().split('T')[0],
        max_devices: 1,
        max_users: 5,
        price_paid: 0,
        currency: 'EGP',
        status: 'active',
        suspended_reason: '',
        features: ERP_MODULES.map((m) => m.id),
        notes: trialPrefill ? `تحويل من نسخة تجريبية — HW: ${trialPrefill.hardware_id}` : '',
      });
    }
    setErrors({});
  }, [editingLicense, trialPrefill, isOpen]);

  if (!isOpen) return null;

  const handlePlanChange = (planId) => {
    const selectedPlan = LICENSE_PLANS.find((p) => p.id === planId);
    if (!selectedPlan) return;
    setQuickMinutes(null);
    if (planId !== 'lifetime') {
      setDurationDays(selectedPlan.days);
      setExpiryMode('on_activation');
    }

    const newExpiry = new Date();
    newExpiry.setDate(newExpiry.getDate() + selectedPlan.days);

    const newFeatures =
      selectedPlan.defaultModules === 'all'
        ? ERP_MODULES.map((m) => m.id)
        : ERP_MODULES.filter((m) => m.category === 'core').map((m) => m.id);

    setFormData((prev) => ({
      ...prev,
      plan: planId,
      expires_at: planId === 'lifetime' ? '' : newExpiry.toISOString().split('T')[0],
      max_users: selectedPlan.defaultUsers || prev.max_users,
      features: newFeatures,
    }));
  };

  const toggleFeature = (featureId) => {
    setFormData((prev) => {
      const exists = prev.features.includes(featureId);
      const updated = exists
        ? prev.features.filter((id) => id !== featureId)
        : [...prev.features, featureId];
      return { ...prev, features: updated };
    });
  };

  const handleSubmit = (e) => {
    e.preventDefault();
    const newErrors = {};
    if (!formData.customer_name.trim()) newErrors.customer_name = 'اسم العميل مطلوب';
    if (!formData.license_key.trim()) newErrors.license_key = 'مفتاح الترخيص مطلوب';
    if (
      formData.plan !== 'lifetime' &&
      quickMinutes === null &&
      expiryMode === 'fixed_date' &&
      !formData.expires_at
    ) {
      newErrors.expires_at = 'تاريخ الانتهاء مطلوب';
    }
    if (
      formData.plan !== 'lifetime' &&
      quickMinutes === null &&
      expiryMode === 'on_activation' &&
      (!Number(durationDays) || Number(durationDays) < 1)
    ) {
      newErrors.expires_at = 'مدة الاشتراك يجب أن تكون يوم واحد على الأقل';
    }
    if (formData.features.length === 0) {
      newErrors.features = 'يجب اختيار موديول واحد على الأقل';
    }

    if (Object.keys(newErrors).length > 0) {
      setErrors(newErrors);
      return;
    }

    let finalExpiresAt = null;
    let finalDurationMinutes = null;
    if (formData.plan !== 'lifetime') {
      if (quickMinutes !== null) {
        finalExpiresAt = null;
        finalDurationMinutes = Math.max(1, Number(quickMinutes));
      } else if (expiryMode === 'on_activation') {
        finalExpiresAt = null;
        finalDurationMinutes = Math.max(1, Number(durationDays)) * 1440;
      } else {
        finalExpiresAt = formData.expires_at
          ? new Date(formData.expires_at + 'T23:59:59.000Z').toISOString()
          : null;
        finalDurationMinutes = null;
      }
    }

    onSave({
      ...formData,
      expires_at: finalExpiresAt,
      duration_minutes: finalDurationMinutes,
      lease_days:
        formData.license_mode === 'offline_file'
          ? null
          : Math.max(1, Number(formData.lease_days) || 30),
    });
  };

  const coreModules = ERP_MODULES.filter((m) => m.category === 'core');
  const addonModules = ERP_MODULES.filter((m) => m.category === 'addon');

  return (
    <div className="fixed inset-0 z-50 flex items-start justify-center p-4 bg-slate-900/40 backdrop-blur-xs overflow-y-auto">
      <div className="relative w-full max-w-4xl rounded-2xl bg-white border border-slate-200 shadow-xl overflow-hidden my-6">
        <div className="flex items-center justify-between px-6 py-4 border-b border-slate-100 bg-slate-50/50">
          <div className="flex items-center gap-3">
            <div className="p-2.5 rounded-xl bg-blue-50 text-blue-600 border border-blue-200/60">
              <KeyRound className="w-5 h-5" />
            </div>
            <div>
              <h2 className="text-base font-bold text-slate-900">
                {editingLicense ? 'تعديل ترخيص وموديولات العميل' : trialPrefill ? 'ترقية نسخة تجريبية لترخيص مدفوع' : 'إصدار ترخيص جديد — مدار ERP'}
              </h2>
              <p className="text-xs text-slate-500 font-medium">
                يعمل بنفس السجل سواء أونلاين (مفتاح) أو أوفلاين (ملف .madarlicense)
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

        <form onSubmit={handleSubmit} className="p-6 space-y-5 text-xs">
          {/* Customer Info */}
          <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
            <div>
              <label className="block font-bold text-slate-700 mb-1">اسم العميل / الشركة *</label>
              <input
                type="text"
                placeholder="مثال: سوبرماركت البركة"
                value={formData.customer_name}
                onChange={(e) => setFormData({ ...formData, customer_name: e.target.value })}
                className="w-full px-3.5 py-2.5 rounded-xl bg-slate-50 border border-slate-200 focus:outline-none focus:border-blue-500 focus:bg-white"
              />
              {errors.customer_name && <span className="text-[11px] text-rose-600 font-semibold mt-1 block">{errors.customer_name}</span>}
            </div>

            <div>
              <label className="block font-bold text-slate-700 mb-1">رقم هاتف العميل</label>
              <input
                type="text"
                dir="ltr"
                placeholder="01012345678"
                value={formData.phone}
                onChange={(e) => setFormData({ ...formData, phone: e.target.value })}
                className="w-full px-3.5 py-2.5 rounded-xl bg-slate-50 border border-slate-200 focus:outline-none focus:border-blue-500 focus:bg-white font-mono text-left"
              />
            </div>

            <div className="md:col-span-2">
              <label className="block font-bold text-slate-700 mb-1">مفتاح الترخيص (License Key) *</label>
              <div className="flex gap-2">
                <input
                  type="text"
                  dir="ltr"
                  value={formData.license_key}
                  onChange={(e) => setFormData({ ...formData, license_key: e.target.value })}
                  className="flex-1 font-mono font-bold tracking-wider px-3.5 py-2.5 rounded-xl bg-slate-50 border border-slate-200 text-blue-700 focus:outline-none focus:border-blue-500 focus:bg-white text-left"
                />
                <button
                  type="button"
                  onClick={() => setFormData((prev) => ({ ...prev, license_key: api.generateRandomKey('POS') }))}
                  className="flex items-center gap-1.5 px-4 py-2 rounded-xl bg-slate-100 hover:bg-slate-200 border border-slate-200 font-bold text-slate-700"
                >
                  <Sparkles className="w-3.5 h-3.5 text-blue-600" />
                  <span>توليد</span>
                </button>
              </div>
              {errors.license_key && <span className="text-[11px] text-rose-600 font-semibold mt-1 block">{errors.license_key}</span>}
            </div>
          </div>

          {/* Plan, Mode, Flavor, Limits */}
          <div className="rounded-2xl p-4 bg-slate-50/70 border border-slate-200 space-y-4">
            <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-6 gap-2">
              {LICENSE_PLANS.map((p) => (
                <button
                  key={p.id}
                  type="button"
                  onClick={() => handlePlanChange(p.id)}
                  className={`p-2.5 rounded-xl border text-right transition-all ${
                    formData.plan === p.id
                      ? 'bg-blue-50 border-blue-600 text-blue-900 shadow-xs'
                      : 'bg-white border-slate-200 text-slate-600 hover:border-slate-300'
                  }`}
                >
                  <div className="font-bold text-[11px]">{p.name}</div>
                  <div className="text-[10px] text-slate-500 mt-0.5">{p.id === 'lifetime' ? 'دائم' : `${p.days} يوم`}</div>
                </button>
              ))}
            </div>

            <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3">
              <div>
                <label className="block font-semibold text-slate-600 mb-1">النسخة (Flavor)</label>
                <select
                  value={formData.flavor}
                  onChange={(e) => setFormData({ ...formData, flavor: e.target.value })}
                  className="w-full px-3 py-2 rounded-xl bg-white border border-slate-200 focus:outline-none focus:border-blue-500"
                >
                  {APP_FLAVORS.map((f) => (
                    <option key={f.id} value={f.id}>{f.name}</option>
                  ))}
                </select>
              </div>

              <div>
                <label className="block font-semibold text-slate-600 mb-1">طريقة التشغيل</label>
                <select
                  value={formData.license_mode}
                  onChange={(e) => setFormData({ ...formData, license_mode: e.target.value })}
                  className="w-full px-3 py-2 rounded-xl bg-white border border-slate-200 focus:outline-none focus:border-blue-500"
                >
                  {LICENSE_MODES.map((m) => (
                    <option key={m.id} value={m.id}>{m.name}</option>
                  ))}
                </select>
              </div>

              <div>
                <div className="flex items-center justify-between gap-1 mb-1">
                  <label className="font-semibold text-slate-600">
                    {formData.plan === 'lifetime'
                      ? 'المدة (مدى الحياة)'
                      : quickMinutes !== null
                        ? 'مدة الاختبار'
                        : expiryMode === 'on_activation'
                          ? 'المدة بالأيام *'
                          : 'تاريخ ثابت *'}
                  </label>
                  <div className="flex items-center gap-1">
                    {formData.plan !== 'lifetime' && quickMinutes === null && (
                      <button
                        type="button"
                        onClick={() => {
                          setExpiryMode((m) => (m === 'on_activation' ? 'fixed_date' : 'on_activation'));
                          setErrors((prev) => ({ ...prev, expires_at: undefined }));
                        }}
                        className="text-[10px] font-bold px-2 py-0.5 rounded-full bg-slate-100 hover:bg-slate-200 text-slate-600 border border-slate-200 transition-colors whitespace-nowrap"
                      >
                        {expiryMode === 'on_activation' ? 'تاريخ ثابت' : 'من التفعيل'}
                      </button>
                    )}
                    {quickMinutes === null ? (
                      <button
                        type="button"
                        onClick={() => {
                          setQuickMinutes(3);
                          setExpiryMode('on_activation');
                          setFormData((prev) => ({
                            ...prev,
                            plan: prev.plan === 'lifetime' ? 'trial' : prev.plan,
                          }));
                          setErrors((prev) => ({ ...prev, expires_at: undefined }));
                        }}
                        className="text-[10px] font-bold px-2 py-0.5 rounded-full bg-amber-50 hover:bg-amber-100 text-amber-800 border border-amber-200 transition-colors whitespace-nowrap"
                      >
                        +3 د
                      </button>
                    ) : (
                      <button
                        type="button"
                        onClick={() => setQuickMinutes(null)}
                        className="text-[10px] font-bold px-2 py-0.5 rounded-full bg-blue-50 hover:bg-blue-100 text-blue-700 border border-blue-200 transition-colors whitespace-nowrap"
                      >
                        إلغاء الاختبار
                      </button>
                    )}
                  </div>
                </div>
                {formData.plan === 'lifetime' ? (
                  <div className="w-full px-3 py-2 rounded-xl bg-purple-50/70 border border-purple-200 text-purple-800 font-bold text-[11px]">
                    دائم بدون تاريخ انتهاء
                  </div>
                ) : quickMinutes !== null ? (
                  <div className="w-full px-3 py-2 rounded-xl bg-amber-50/80 border border-amber-200 text-amber-900 font-bold text-[11px]">
                    يبدأ العد ({quickMinutes} دقائق) من أول تفعيل للعميل
                  </div>
                ) : expiryMode === 'on_activation' ? (
                  <div className="space-y-1">
                    <input
                      type="number"
                      min="1"
                      max="3650"
                      value={durationDays}
                      onChange={(e) => setDurationDays(e.target.value)}
                      className="w-full px-3 py-2 rounded-xl bg-white border border-sky-200 focus:outline-none focus:border-blue-500 font-mono"
                    />
                    <span className="text-[10px] text-sky-700 font-semibold block">
                      يبدأ العد من لحظة أول تفعيل للعميل
                    </span>
                  </div>
                ) : (
                  <input
                    type="date"
                    value={formData.expires_at}
                    onChange={(e) => {
                      setQuickMinutes(null);
                      setFormData({ ...formData, expires_at: e.target.value });
                    }}
                    className="w-full px-3 py-2 rounded-xl bg-white border border-slate-200 focus:outline-none focus:border-blue-500"
                  />
                )}
                {errors.expires_at && <span className="text-[11px] text-rose-600">{errors.expires_at}</span>}
              </div>

              <div>
                <label className="block font-semibold text-slate-600 mb-1">مدة تجديد الـ Lease (أيام)</label>
                <input
                  type="number"
                  min="1"
                  max="3650"
                  disabled={formData.license_mode === 'offline_file'}
                  value={formData.license_mode === 'offline_file' ? '' : formData.lease_days}
                  placeholder={formData.license_mode === 'offline_file' ? 'كامل المدة' : '30'}
                  onChange={(e) => setFormData({ ...formData, lease_days: e.target.value })}
                  className="w-full px-3 py-2 rounded-xl bg-white border border-slate-200 disabled:bg-slate-100 disabled:text-slate-400"
                />
              </div>

              <div>
                <label className="block font-semibold text-slate-600 mb-1">الحد الأقصى للأجهزة</label>
                <input
                  type="number"
                  min="1"
                  max="100"
                  value={formData.max_devices}
                  onChange={(e) => setFormData({ ...formData, max_devices: parseInt(e.target.value, 10) || 1 })}
                  className="w-full px-3 py-2 rounded-xl bg-white border border-slate-200"
                />
              </div>

              <div>
                <label className="block font-semibold text-slate-600 mb-1">الحد الأقصى للمستخدمين</label>
                <input
                  type="number"
                  min="1"
                  max="200"
                  value={formData.max_users}
                  onChange={(e) => setFormData({ ...formData, max_users: parseInt(e.target.value, 10) || 1 })}
                  className="w-full px-3 py-2 rounded-xl bg-white border border-slate-200"
                />
              </div>

              <div>
                <label className="block font-semibold text-slate-600 mb-1">المبلغ المدفوع (ج.م)</label>
                <input
                  type="number"
                  min="0"
                  step="0.01"
                  value={formData.price_paid}
                  onChange={(e) => setFormData({ ...formData, price_paid: e.target.value })}
                  className="w-full px-3 py-2 rounded-xl bg-white border border-slate-200 font-mono"
                />
              </div>

              <div>
                <label className="block font-semibold text-slate-600 mb-1">الحالة</label>
                <select
                  value={formData.status}
                  onChange={(e) => setFormData({ ...formData, status: e.target.value })}
                  className="w-full px-3 py-2 rounded-xl bg-white border border-slate-200"
                >
                  <option value="active">نشط</option>
                  <option value="suspended">موقوف مؤقتاً</option>
                  <option value="revoked">ملغي نهائياً</option>
                </select>
              </div>
            </div>

            {formData.status !== 'active' && (
              <div>
                <label className="block font-semibold text-rose-700 mb-1">سبب الإيقاف (يظهر للعميل عند رفض التفعيل)</label>
                <input
                  type="text"
                  placeholder="مثال: برجاء سداد قسط التجديد لإعادة تشغيل النظام"
                  value={formData.suspended_reason}
                  onChange={(e) => setFormData({ ...formData, suspended_reason: e.target.value })}
                  className="w-full px-3 py-2 rounded-xl bg-rose-50/50 border border-rose-200 focus:outline-none focus:border-rose-400"
                />
              </div>
            )}
          </div>

          {/* 19 Canonical Modules */}
          <div className="rounded-2xl p-4 bg-slate-50/70 border border-slate-200 space-y-3">
            <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-2 border-b border-slate-200/80 pb-3">
              <div>
                <h3 className="font-bold text-slate-900 flex items-center gap-1.5">
                  <Layers className="w-4 h-4 text-blue-600" />
                  <span>الموديولات المتاحة ({formData.features.length} / {ERP_MODULES.length})</span>
                </h3>
                {errors.features && <span className="text-[11px] text-rose-600 font-semibold">{errors.features}</span>}
              </div>
              <div className="flex items-center gap-2">
                <button
                  type="button"
                  onClick={() => setFormData((p) => ({ ...p, features: ERP_MODULES.map((m) => m.id) }))}
                  className="px-2.5 py-1 rounded-lg bg-blue-50 hover:bg-blue-100 text-blue-700 font-bold border border-blue-200"
                >
                  تفعيل الكل
                </button>
                <button
                  type="button"
                  onClick={() => setFormData((p) => ({ ...p, features: ERP_MODULES.filter((m) => m.category === 'core').map((m) => m.id) }))}
                  className="px-2.5 py-1 rounded-lg bg-white hover:bg-slate-100 text-slate-700 font-semibold border border-slate-200"
                >
                  الأساسي فقط
                </button>
                <button
                  type="button"
                  onClick={() => setFormData((p) => ({ ...p, features: [] }))}
                  className="px-2.5 py-1 rounded-lg bg-white hover:bg-slate-100 text-slate-500 font-semibold border border-slate-200"
                >
                  مسح
                </button>
              </div>
            </div>

            <div>
              <div className="text-[11px] font-bold text-blue-700 mb-2">الوحدات الأساسية ({coreModules.length})</div>
              <div className="grid grid-cols-1 sm:grid-cols-2 md:grid-cols-3 gap-2">
                {coreModules.map((mod) => {
                  const isChecked = formData.features.includes(mod.id);
                  return (
                    <div
                      key={mod.id}
                      onClick={() => toggleFeature(mod.id)}
                      className={`cursor-pointer p-2.5 rounded-xl border flex items-start gap-2 select-none ${
                        isChecked ? 'bg-blue-50/70 border-blue-300' : 'bg-white border-slate-200 hover:border-slate-300'
                      }`}
                    >
                      <div className={`mt-0.5 rounded p-0.5 ${isChecked ? 'bg-blue-600 text-white' : 'border border-slate-300 text-transparent'}`}>
                        <Check className="w-3 h-3" />
                      </div>
                      <div className="flex-1 min-w-0">
                        <div className="font-bold text-slate-900">{mod.name}</div>
                        <div className="text-[10px] text-slate-500 font-mono">{mod.id}</div>
                      </div>
                    </div>
                  );
                })}
              </div>
            </div>

            <div className="pt-2">
              <div className="text-[11px] font-bold text-purple-700 mb-2">الوحدات الإضافية ({addonModules.length})</div>
              <div className="grid grid-cols-1 sm:grid-cols-2 md:grid-cols-3 gap-2">
                {addonModules.map((mod) => {
                  const isChecked = formData.features.includes(mod.id);
                  return (
                    <div
                      key={mod.id}
                      onClick={() => toggleFeature(mod.id)}
                      className={`cursor-pointer p-2.5 rounded-xl border flex items-start gap-2 select-none ${
                        isChecked ? 'bg-purple-50/70 border-purple-300' : 'bg-white border-slate-200 hover:border-slate-300'
                      }`}
                    >
                      <div className={`mt-0.5 rounded p-0.5 ${isChecked ? 'bg-purple-600 text-white' : 'border border-slate-300 text-transparent'}`}>
                        <Check className="w-3 h-3" />
                      </div>
                      <div className="flex-1 min-w-0">
                        <div className="font-bold text-purple-900">{mod.name}</div>
                        <div className="text-[10px] text-slate-500 font-mono">{mod.id}</div>
                      </div>
                    </div>
                  );
                })}
              </div>
            </div>
          </div>

          <div>
            <label className="block font-bold text-slate-700 mb-1">ملاحظات داخلية</label>
            <textarea
              rows="2"
              value={formData.notes}
              onChange={(e) => setFormData({ ...formData, notes: e.target.value })}
              className="w-full px-3.5 py-2 rounded-xl bg-slate-50 border border-slate-200 focus:outline-none focus:border-blue-500 focus:bg-white"
            />
          </div>

          <div className="flex items-center justify-end gap-3 pt-3 border-t border-slate-100">
            <button
              type="button"
              onClick={onClose}
              className="px-4 py-2 rounded-xl bg-slate-100 hover:bg-slate-200 font-bold text-slate-600"
            >
              إلغاء
            </button>
            <button
              type="submit"
              className="px-6 py-2 rounded-xl bg-blue-600 hover:bg-blue-500 font-bold text-white shadow-xs"
            >
              {editingLicense ? 'حفظ التعديلات' : 'إصدار الترخيص الآن'}
            </button>
          </div>
        </form>
      </div>
    </div>
  );
}
