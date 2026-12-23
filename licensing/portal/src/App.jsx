import React, { useState, useEffect, useCallback } from 'react';
import Sidebar from './components/Sidebar';
import Header from './components/Header';
import StatsGrid from './components/StatsGrid';
import LicenseTable from './components/LicenseTable';
import OverviewView from './components/OverviewView';
import ConnectedDevicesView from './components/ConnectedDevicesView';
import ModulesCatalogView from './components/ModulesCatalogView';
import AuditLogsView from './components/AuditLogsView';
import TrialsView from './components/TrialsView';
import LicenseModal from './components/LicenseModal';
import DevicesModal from './components/DevicesModal';
import OfflineExportModal from './components/OfflineExportModal';
import ConfigModal from './components/ConfigModal';
import LoginScreen from './components/LoginScreen';
import Toast from './components/Toast';
import { api } from './services/api';

export default function App() {
  const [config, setConfig] = useState(() => api.loadConfig());
  const [session, setSession] = useState(null);
  const [authReady, setAuthReady] = useState(!api.isSupabaseMode);

  const [currentTab, setCurrentTab] = useState('licenses');
  const [isSidebarOpen, setIsSidebarOpen] = useState(false);

  const [licenses, setLicenses] = useState([]);
  const [allDevices, setAllDevices] = useState([]);
  const [auditLogs, setAuditLogs] = useState([]);
  const [trials, setTrials] = useState([]);
  const [loading, setLoading] = useState(false);
  const [searchQuery, setSearchQuery] = useState('');

  // Modals state
  const [isLicenseModalOpen, setIsLicenseModalOpen] = useState(false);
  const [editingLicense, setEditingLicense] = useState(null);
  const [trialPrefill, setTrialPrefill] = useState(null);

  const [isDevicesModalOpen, setIsDevicesModalOpen] = useState(false);
  const [selectedLicenseForDevices, setSelectedLicenseForDevices] = useState(null);

  const [isOfflineExportOpen, setIsOfflineExportOpen] = useState(false);
  const [selectedLicenseForExport, setSelectedLicenseForExport] = useState(null);

  const [isConfigModalOpen, setIsConfigModalOpen] = useState(false);

  const [toast, setToast] = useState(null);

  const showToast = useCallback((message, type = 'success') => {
    setToast({ message, type });
    setTimeout(() => setToast(null), 3500);
  }, []);

  // Auth lifecycle for Supabase mode
  useEffect(() => {
    if (!api.isSupabaseMode) {
      setAuthReady(true);
      setSession(null);
      return undefined;
    }

    let active = true;
    api.getSession()
      .then((s) => {
        if (active) setSession(s);
      })
      .catch(() => {
        if (active) setSession(null);
      })
      .finally(() => {
        if (active) setAuthReady(true);
      });

    const { data } = api.onAuthStateChange((_event, nextSession) => {
      if (active) setSession(nextSession);
    });

    return () => {
      active = false;
      data?.subscription?.unsubscribe?.();
    };
  }, [config.mode]);

  const fetchAllData = useCallback(async () => {
    if (api.isSupabaseMode && !session) return;
    setLoading(true);
    try {
      const [lics, devs, logs, trls] = await Promise.all([
        api.getLicenses(),
        api.getAllDevices().catch(() => []),
        api.getAuditLogs(100).catch(() => []),
        api.getTrialInstallations().catch(() => []),
      ]);
      setLicenses(lics);
      setAllDevices(devs);
      setAuditLogs(logs);
      setTrials(trls);
    } catch (err) {
      console.error('Failed to load dashboard data:', err);
      showToast('تعذر جلب البيانات: ' + (err.message || 'خطأ في الاتصال'), 'error');
    } finally {
      setLoading(false);
    }
  }, [session, showToast]);

  useEffect(() => {
    if (authReady && (!api.isSupabaseMode || session)) {
      fetchAllData();
    }
  }, [authReady, session, fetchAllData]);

  const handleSignOut = async () => {
    await api.signOut();
    setSession(null);
    setLicenses([]);
    setAllDevices([]);
    setAuditLogs([]);
    setTrials([]);
  };

  const handleCreateOrUpdate = async (formData) => {
    try {
      if (editingLicense) {
        await api.updateLicense(editingLicense.id, formData);
        showToast('تم تحديث بيانات وموديولات العميل بنجاح');
      } else {
        const created = await api.createLicense(formData);
        if (trialPrefill?.id && created?.id) {
          await api.linkConvertedTrial(trialPrefill.id, created.id).catch(() => {});
        }
        showToast('تم إصدار الترخيص الجديد بنجاح');
      }
      setIsLicenseModalOpen(false);
      setEditingLicense(null);
      setTrialPrefill(null);
      fetchAllData();
    } catch (err) {
      showToast('حدث خطأ أثناء الحفظ: ' + err.message, 'error');
    }
  };

  const handleToggleStatus = async (license) => {
    const newStatus = license.status === 'active' ? 'suspended' : 'active';
    let suspendedReason = null;
    if (newStatus === 'suspended') {
      const reason = prompt('سبب إيقاف الترخيص (اختياري):', license.suspended_reason || 'برجاء مراجعة حالة الاشتراك مع الدعم الفني');
      if (reason === null) return;
      suspendedReason = reason.trim() || null;
    }
    try {
      await api.updateLicense(license.id, {
        status: newStatus,
        suspended_reason: suspendedReason,
      });
      showToast(newStatus === 'active' ? 'تم إعادة فتح الترخيص بنجاح' : 'تم إيقاف الترخيص عن بُعد');
      fetchAllData();
    } catch (err) {
      showToast('فشل تعديل الحالة: ' + err.message, 'error');
    }
  };

  const handleExtend = async (license, addDays) => {
    try {
      await api.extendLicense(license, addDays);
      showToast(`تم تمديد ترخيص "${license.customer_name}" بمقدار ${addDays} يوم`);
      fetchAllData();
    } catch (err) {
      showToast('فشل تمديد الاشتراك: ' + err.message, 'error');
    }
  };

  const handleDelete = async (license) => {
    if (!confirm(`هل أنت متأكد من حذف ترخيص "${license.customer_name}"؟`)) return;
    try {
      await api.deleteLicense(license.id);
      showToast('تم حذف الترخيص');
      fetchAllData();
    } catch (err) {
      showToast('فشل حذف الترخيص: ' + err.message, 'error');
    }
  };

  const handleUnbindFromView = async (device) => {
    if (!confirm('هل تريد فك ارتباط هذا الجهاز؟ سيتمكن العميل من التفعيل على جهاز جديد.')) return;
    try {
      await api.unbindDevice(device.id);
      showToast('تم فك ارتباط الجهاز بنجاح');
      fetchAllData();
    } catch (e) {
      showToast('فشل فك الارتباط: ' + e.message, 'error');
    }
  };

  const handleConvertTrial = (trial) => {
    setEditingLicense(null);
    setTrialPrefill(trial);
    setIsLicenseModalOpen(true);
  };

  // Auth gate
  if (!authReady) {
    return (
      <div className="min-h-screen flex items-center justify-center bg-[#F8FAFC] font-['Cairo',sans-serif] text-xs font-bold text-slate-500">
        جاري التحقق من جلسة الدخول...
      </div>
    );
  }

  if (api.isSupabaseMode && !session) {
    return <LoginScreen onAuthenticated={(s) => setSession(s)} />;
  }

  const totalDevices = licenses.reduce((sum, l) => sum + (l.bound_devices_count || 0), 0);

  return (
    <div className="min-h-screen bg-[#F8FAFC] text-slate-900 font-['Cairo',sans-serif] flex">
      <Sidebar
        currentTab={currentTab}
        setCurrentTab={(tab) => {
          if (tab === 'settings') {
            setIsConfigModalOpen(true);
          } else {
            setCurrentTab(tab);
          }
        }}
        isOpen={isSidebarOpen}
        setIsOpen={setIsSidebarOpen}
        licenseCount={licenses.length}
        deviceCount={totalDevices}
        trialCount={trials.length}
        userEmail={session?.user?.email || null}
        onSignOut={handleSignOut}
      />

      <div className="flex-1 lg:mr-72 flex flex-col min-h-screen min-w-0">
        <Header
          onToggleSidebar={() => setIsSidebarOpen((prev) => !prev)}
          config={config}
          onOpenConfig={() => setIsConfigModalOpen(true)}
          onOpenCreate={() => {
            setEditingLicense(null);
            setTrialPrefill(null);
            setIsLicenseModalOpen(true);
          }}
          onRefresh={fetchAllData}
          loading={loading}
          searchQuery={searchQuery}
          setSearchQuery={setSearchQuery}
          onSignOut={handleSignOut}
          showSignOut={api.isSupabaseMode}
        />

        <main className="flex-1 max-w-7xl w-full mx-auto px-4 sm:px-6 lg:px-8 py-6 sm:py-8">
          {currentTab === 'licenses' && (
            <div className="space-y-6">
              <StatsGrid licenses={licenses} />
              <LicenseTable
                licenses={licenses}
                onEdit={(lic) => {
                  setEditingLicense(lic);
                  setTrialPrefill(null);
                  setIsLicenseModalOpen(true);
                }}
                onManageDevices={(lic) => {
                  setSelectedLicenseForDevices(lic);
                  setIsDevicesModalOpen(true);
                }}
                onToggleStatus={handleToggleStatus}
                onDelete={handleDelete}
                onExtend={handleExtend}
                onExportOffline={(lic) => {
                  setSelectedLicenseForExport(lic);
                  setIsOfflineExportOpen(true);
                }}
                onCopyKey={(key) => showToast(`تم نسخ المفتاح: ${key}`)}
                searchQuery={searchQuery}
                setSearchQuery={setSearchQuery}
              />
            </div>
          )}

          {currentTab === 'trials' && (
            <TrialsView
              trials={trials}
              loading={loading}
              onConvertTrial={handleConvertTrial}
            />
          )}

          {currentTab === 'overview' && (
            <div className="space-y-6">
              <StatsGrid licenses={licenses} />
              <OverviewView
                licenses={licenses}
                events={auditLogs}
                onOpenCreate={() => {
                  setEditingLicense(null);
                  setTrialPrefill(null);
                  setIsLicenseModalOpen(true);
                }}
                onGoToLicenses={() => setCurrentTab('licenses')}
              />
            </div>
          )}

          {currentTab === 'devices' && (
            <ConnectedDevicesView
              devices={allDevices}
              loading={loading}
              onUnbindDevice={handleUnbindFromView}
            />
          )}

          {currentTab === 'modules' && (
            <ModulesCatalogView licenses={licenses} />
          )}

          {currentTab === 'audit' && (
            <AuditLogsView events={auditLogs} loading={loading} />
          )}
        </main>
      </div>

      <LicenseModal
        isOpen={isLicenseModalOpen}
        onClose={() => {
          setIsLicenseModalOpen(false);
          setEditingLicense(null);
          setTrialPrefill(null);
        }}
        onSave={handleCreateOrUpdate}
        editingLicense={editingLicense}
        trialPrefill={trialPrefill}
      />

      <DevicesModal
        isOpen={isDevicesModalOpen}
        onClose={() => setIsDevicesModalOpen(false)}
        license={selectedLicenseForDevices}
        onDeviceUnbound={fetchAllData}
      />

      <OfflineExportModal
        isOpen={isOfflineExportOpen}
        onClose={() => setIsOfflineExportOpen(false)}
        license={selectedLicenseForExport}
        onExported={(filename) => {
          showToast(`تم تصدير وتحميل الملف: ${filename}`);
          fetchAllData();
        }}
      />

      <ConfigModal
        isOpen={isConfigModalOpen}
        onClose={() => setIsConfigModalOpen(false)}
        onSaveConfig={(next) => {
          setConfig(next);
          fetchAllData();
        }}
      />

      <Toast toast={toast} />
    </div>
  );
}
