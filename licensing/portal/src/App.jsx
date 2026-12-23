import React, { useState, useEffect, useCallback, useRef } from 'react';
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
import SplashScreen from './components/SplashScreen';
import {
  StatsGridSkeleton,
  LicenseTableSkeleton,
  OverviewSkeleton,
  TablePageSkeleton,
  AuditLogsSkeleton,
  ModulesCatalogSkeleton,
} from './components/Skeletons';
import Toast from './components/Toast';
import { api } from './services/api';

const wait = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

export default function App() {
  const [config, setConfig] = useState(() => api.loadConfig());
  const [session, setSession] = useState(null);
  const [authReady, setAuthReady] = useState(!api.isSupabaseMode);
  const [showSplash, setShowSplash] = useState(true);
  const [splashExiting, setSplashExiting] = useState(false);

  const [currentTab, setCurrentTab] = useState('licenses');
  const [tabLoading, setTabLoading] = useState(false);
  const tabTimerRef = useRef(null);
  const [isSidebarOpen, setIsSidebarOpen] = useState(false);

  const [licenses, setLicenses] = useState([]);
  const [allDevices, setAllDevices] = useState([]);
  const [auditLogs, setAuditLogs] = useState([]);
  const [trials, setTrials] = useState([]);
  const [loading, setLoading] = useState(false);
  const [initialLoading, setInitialLoading] = useState(true);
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

  // Auth lifecycle + branded splash screen
  useEffect(() => {
    let active = true;
    const minSplash = wait(950);

    const resolveAuth = api.isSupabaseMode
      ? api.getSession()
          .then((s) => {
            if (active) setSession(s);
          })
          .catch(() => {
            if (active) setSession(null);
          })
      : Promise.resolve().then(() => {
          if (active) setSession(null);
        });

    Promise.all([resolveAuth, minSplash]).finally(() => {
      if (!active) return;
      setAuthReady(true);
      setSplashExiting(true);
      setTimeout(() => {
        if (active) setShowSplash(false);
      }, 280);
    });

    if (!api.isSupabaseMode) {
      return () => {
        active = false;
      };
    }

    const { data } = api.onAuthStateChange((_event, nextSession) => {
      if (active) setSession(nextSession);
    });

    return () => {
      active = false;
      data?.subscription?.unsubscribe?.();
    };
  }, [config.mode]);

  useEffect(() => () => {
    if (tabTimerRef.current) clearTimeout(tabTimerRef.current);
  }, []);

  const handleTabChange = useCallback((tab) => {
    if (tab === 'settings') {
      setIsConfigModalOpen(true);
      return;
    }
    if (tab === currentTab) return;
    setCurrentTab(tab);
    setTabLoading(true);
    if (tabTimerRef.current) clearTimeout(tabTimerRef.current);
    tabTimerRef.current = setTimeout(() => {
      setTabLoading(false);
    }, 280);
  }, [currentTab]);

  const fetchAllData = useCallback(async () => {
    if (api.isSupabaseMode && !session) return;
    setLoading(true);
    try {
      const [[lics, devs, logs, trls]] = await Promise.all([
        Promise.all([
          api.getLicenses(),
          api.getAllDevices().catch(() => []),
          api.getAuditLogs(100).catch(() => []),
          api.getTrialInstallations().catch(() => []),
        ]),
        wait(650),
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
      setInitialLoading(false);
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
    setInitialLoading(true);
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

  // Auth gate + splash overlay
  if (!authReady) {
    return <SplashScreen exiting={false} />;
  }

  if (api.isSupabaseMode && !session) {
    return (
      <>
        <LoginScreen onAuthenticated={(s) => setSession(s)} />
        {showSplash && <SplashScreen exiting={splashExiting} />}
      </>
    );
  }

  const totalDevices = licenses.reduce((sum, l) => sum + (l.bound_devices_count || 0), 0);
  const showContainerSkeleton = initialLoading || loading || tabLoading;

  return (
    <div className="min-h-screen bg-[#F8FAFC] text-slate-900 font-['Cairo',sans-serif] flex">
      {showSplash && <SplashScreen exiting={splashExiting} />}
      <Sidebar
        currentTab={currentTab}
        setCurrentTab={handleTabChange}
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
            showContainerSkeleton ? (
              <div className="space-y-6">
                <StatsGridSkeleton />
                <LicenseTableSkeleton />
              </div>
            ) : (
              <div className="space-y-6 animate-card-reveal">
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
            )
          )}

          {currentTab === 'trials' && (
            showContainerSkeleton ? (
              <TablePageSkeleton rows={5} />
            ) : (
              <div className="animate-card-reveal">
                <TrialsView
                  trials={trials}
                  loading={false}
                  onConvertTrial={handleConvertTrial}
                />
              </div>
            )
          )}

          {currentTab === 'overview' && (
            showContainerSkeleton ? (
              <div className="space-y-6">
                <StatsGridSkeleton />
                <OverviewSkeleton />
              </div>
            ) : (
              <div className="space-y-6 animate-card-reveal">
                <StatsGrid licenses={licenses} />
                <OverviewView
                  licenses={licenses}
                  events={auditLogs}
                  onOpenCreate={() => {
                    setEditingLicense(null);
                    setTrialPrefill(null);
                    setIsLicenseModalOpen(true);
                  }}
                  onGoToLicenses={() => handleTabChange('licenses')}
                />
              </div>
            )
          )}

          {currentTab === 'devices' && (
            showContainerSkeleton ? (
              <TablePageSkeleton rows={5} />
            ) : (
              <div className="animate-card-reveal">
                <ConnectedDevicesView
                  devices={allDevices}
                  loading={false}
                  onUnbindDevice={handleUnbindFromView}
                />
              </div>
            )
          )}

          {currentTab === 'modules' && (
            showContainerSkeleton ? (
              <ModulesCatalogSkeleton />
            ) : (
              <div className="animate-card-reveal">
                <ModulesCatalogView licenses={licenses} />
              </div>
            )
          )}

          {currentTab === 'audit' && (
            showContainerSkeleton ? (
              <AuditLogsSkeleton />
            ) : (
              <div className="animate-card-reveal">
                <AuditLogsView events={auditLogs} loading={false} />
              </div>
            )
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
