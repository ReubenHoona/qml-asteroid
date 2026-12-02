/*
 * Copyright (C) 2026 eos
 * SPDX-License-Identifier: BSD-3-Clause
 *
 * R23-D (R19-B L2): BluetoothStatus's turning states from BlueZ's Adapter1.PowerState ("off-enabling",
 * "on-disabling"; BlueZ 5.84 src/adapter.c adapter_power_state_str), whoever starts the change. BlueZ's
 * object tree and its PropertiesChanged signals are handed to the class as QtDBus would (parsed objects,
 * a signal message with the adapter's path); no bus is used (the system bus address points nowhere), so
 * nothing of the machine running the test is read. Invented paths and values only.
 *
 * Build: tests/btstatus/CMakeLists.txt (host), or tests/run-qemu.sh btstatus (aarch64, qemu).
 */
#include <QtTest>
#include <QDBusMessage>
#include <QSignalSpy>

#include "bluetoothstatus.h"

typedef QMap<QString, InterfaceList> Objects;

class TestBluetoothStatus : public QObject
{
    Q_OBJECT

private:
    static InterfaceList adapter(bool powered, const QString &state = QString())
    {
        QMap<QString, QVariant> p;
        p.insert("Powered", powered);
        if (!state.isEmpty())
            p.insert("PowerState", state);
        InterfaceList l;
        l.insert("org.bluez.Adapter1", p);
        return l;
    }
    static InterfaceList device(bool connected)
    {
        QMap<QString, QVariant> p;
        p.insert("Connected", connected);
        InterfaceList l;
        l.insert("org.bluez.Device1", p);
        return l;
    }
    /* a fresh BluetoothStatus whose first (failed) GetManagedObjects has come back */
    static BluetoothStatus *make(QObject *parent)
    {
        BluetoothStatus *b = new BluetoothStatus(parent);
        QTest::qWait(100);
        return b;
    }
    static void objects(BluetoothStatus *b, const Objects &o)
    {
        b->applyObjects(o);
    }
    /* BlueZ's PropertiesChanged of interface on path */
    static void changed(BluetoothStatus *b, const QString &path, const QString &interface, const QVariantMap &props)
    {
        const QDBusMessage m = QDBusMessage::createSignal(path, "org.freedesktop.DBus.Properties", "PropertiesChanged");
        b->adapterPropertiesChanged(interface, props, QStringList(), m);
    }

private slots:
    void initTestCase()
    {
        // no system bus: nothing of the machine's own BlueZ is read
        qputenv("DBUS_SYSTEM_BUS_ADDRESS", "unix:path=/nonexistent/tst_btstatus");
    }

    void test_1_nothing_known()
    {
        QObject o;
        BluetoothStatus *b = make(&o);
        QCOMPARE(b->getPowered(), false);
        QCOMPARE(b->getConnected(), false);
        QCOMPARE(b->powerState(), QString());
        QCOMPARE(b->turningOn(), false);
        QCOMPARE(b->turningOff(), false);
        // the QML names
        QCOMPARE(b->property("powerState").toString(), QString());
        QCOMPARE(b->property("turningOn").toBool(), false);
        QCOMPARE(b->property("turningOff").toBool(), false);
    }

    void test_2_on_and_connected()
    {
        QObject o;
        BluetoothStatus *b = make(&o);
        QSignalSpy pw(b, &BluetoothStatus::poweredChanged);
        QSignalSpy st(b, &BluetoothStatus::powerStateChanged);
        QSignalSpy co(b, &BluetoothStatus::connectedChanged);
        Objects t;
        t.insert("/org/bluez/hci0", adapter(true, "on"));
        t.insert("/org/bluez/hci0/dev_00_00_00_00_00_01", device(true));
        objects(b, t);
        QCOMPARE(b->getPowered(), true);
        QCOMPARE(b->getConnected(), true);
        QCOMPARE(b->powerState(), QStringLiteral("on"));
        QCOMPARE(pw.count(), 1);
        QCOMPARE(st.count(), 1);
        QCOMPARE(co.count(), 1);
        objects(b, t);
        QCOMPARE(pw.count() + st.count() + co.count(), 3);   // the same tree again: no signal
    }

    void test_3_turning_on()
    {
        QObject o;
        BluetoothStatus *b = make(&o);
        Objects t;
        t.insert("/org/bluez/hci0", adapter(false, "off"));
        objects(b, t);
        QCOMPARE(b->powerState(), QStringLiteral("off"));
        QSignalSpy st(b, &BluetoothStatus::powerStateChanged);
        QSignalSpy pw(b, &BluetoothStatus::poweredChanged);
        changed(b, "/org/bluez/hci0", "org.bluez.Adapter1", {{"PowerState", "off-enabling"}});
        QCOMPARE(b->turningOn(), true);     // at once, from the signal itself
        QCOMPARE(b->turningOff(), false);
        QCOMPARE(b->getPowered(), false);
        QCOMPARE(st.count(), 1);
        changed(b, "/org/bluez/hci0", "org.bluez.Adapter1", {{"Powered", true}, {"PowerState", "on"}});
        QCOMPARE(b->turningOn(), false);
        QCOMPARE(b->getPowered(), true);
        QCOMPARE(b->powerState(), QStringLiteral("on"));
        QCOMPARE(st.count(), 2);
        QCOMPARE(pw.count(), 1);
    }

    void test_4_turning_off()
    {
        QObject o;
        BluetoothStatus *b = make(&o);
        Objects t;
        t.insert("/org/bluez/hci0", adapter(true, "on"));
        objects(b, t);
        changed(b, "/org/bluez/hci0", "org.bluez.Adapter1", {{"PowerState", "on-disabling"}});
        QCOMPARE(b->turningOff(), true);
        QCOMPARE(b->turningOn(), false);
        QCOMPARE(b->getPowered(), true);    // still on while it turns off
        changed(b, "/org/bluez/hci0", "org.bluez.Adapter1", {{"PowerState", "off"}});
        changed(b, "/org/bluez/hci0", "org.bluez.Adapter1", {{"Powered", false}});
        QCOMPARE(b->turningOff(), false);
        QCOMPARE(b->getPowered(), false);
        QCOMPARE(b->powerState(), QStringLiteral("off"));
    }

    void test_5_turning_from_the_tree()
    {
        // a refresh that lands while the adapter turns: GetManagedObjects carries PowerState too
        QObject o;
        BluetoothStatus *b = make(&o);
        Objects t;
        t.insert("/org/bluez/hci0", adapter(false, "off-enabling"));
        objects(b, t);
        QCOMPARE(b->turningOn(), true);
        t.insert("/org/bluez/hci0", adapter(true, "on-disabling"));
        objects(b, t);
        QCOMPARE(b->turningOff(), true);
        t.insert("/org/bluez/hci0", adapter(false, "off-blocked"));
        objects(b, t);
        QCOMPARE(b->powerState(), QStringLiteral("off-blocked"));
        QCOMPARE(b->turningOn(), false);
        QCOMPARE(b->turningOff(), false);
    }

    void test_6_older_bluez_without_power_state()
    {
        QObject o;
        BluetoothStatus *b = make(&o);
        Objects t;
        t.insert("/org/bluez/hci0", adapter(true));
        objects(b, t);
        QCOMPARE(b->powerState(), QStringLiteral("on"));
        changed(b, "/org/bluez/hci0", "org.bluez.Adapter1", {{"Powered", false}});
        QCOMPARE(b->powerState(), QStringLiteral("off"));
        QCOMPARE(b->turningOn(), false);
        QCOMPARE(b->turningOff(), false);
    }

    void test_7_other_signals_ignored()
    {
        QObject o;
        BluetoothStatus *b = make(&o);
        Objects t;
        t.insert("/org/bluez/hci0", adapter(true, "on"));
        objects(b, t);
        QSignalSpy st(b, &BluetoothStatus::powerStateChanged);
        changed(b, "/org/bluez/hci0", "org.bluez.Media1", {{"PowerState", "on-disabling"}});
        changed(b, "/org/bluez/hci9", "org.bluez.Adapter1", {{"PowerState", "on-disabling"}});
        QCOMPARE(st.count(), 0);
        QCOMPARE(b->powerState(), QStringLiteral("on"));
    }

    void test_8_first_adapter_and_any_powered()
    {
        QObject o;
        BluetoothStatus *b = make(&o);
        Objects t;
        t.insert("/org/bluez/hci0", adapter(false, "off-enabling"));
        t.insert("/org/bluez/hci1", adapter(true, "on"));
        objects(b, t);
        QCOMPARE(b->getPowered(), true);                        // as before: any adapter powered
        QCOMPARE(b->powerState(), QStringLiteral("off-enabling")); // hci0, the one setPowered drives
        QCOMPARE(b->turningOn(), true);
    }

    void test_9_bluez_gone()
    {
        QObject o;
        BluetoothStatus *b = make(&o);
        Objects t;
        t.insert("/org/bluez/hci0", adapter(true, "on"));
        t.insert("/org/bluez/hci0/dev_00_00_00_00_00_01", device(true));
        objects(b, t);
        b->serviceUnregistered("org.bluez");
        QCOMPARE(b->getPowered(), false);
        QCOMPARE(b->getConnected(), false);
        QCOMPARE(b->powerState(), QString());
        objects(b, Objects());
        QCOMPARE(b->powerState(), QString());   // no adapter
    }
};

QTEST_GUILESS_MAIN(TestBluetoothStatus)
#include "tst_btstatus.moc"
