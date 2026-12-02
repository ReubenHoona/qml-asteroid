/*
 * Copyright (C) 2016 - Florent Revest <revestflo@gmail.com>
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program. If not, see <http://www.gnu.org/licenses/>.
 */

#include "bluetoothstatus.h"

#include <QDBusServiceWatcher>
#include <QDBusConnection>
#include <QDBusInterface>
#include <QDBusArgument>
#include <QDBusMessage>
#include <QDBusPendingCall>
#include <QDBusPendingCallWatcher>

#include <QDBusMetaType>

static const char ADAPTER[] = "org.bluez.Adapter1";
static const char DEVICE[] = "org.bluez.Device1";

BluetoothStatus::BluetoothStatus(QObject *parent) : QObject(parent), mBus(QDBusConnection::systemBus())
{
    mPowered = false;
    mConnected = false;

    qDBusRegisterMetaType<InterfaceList>();

    mWatcher = new QDBusServiceWatcher("org.bluez", QDBusConnection::systemBus());
    connect(mWatcher, SIGNAL(serviceRegistered(const QString&)), this, SLOT(serviceRegistered(const QString&)));
    connect(mWatcher, SIGNAL(serviceUnregistered(const QString&)), this, SLOT(serviceUnregistered(const QString&)));

    // Subscribe and kick off an async fetch unconditionally; if org.bluez is
    // not up yet the reply just errors out (treated as unpowered) and the
    // service watcher re-fetches once it appears.
    serviceRegistered("org.bluez");
}

void BluetoothStatus::serviceRegistered(const QString& name)
{
    mBus.connect("org.bluez", "/", "org.freedesktop.DBus.ObjectManager", "InterfacesAdded", this, SLOT(InterfacesAdded(QDBusObjectPath, InterfaceList)));
    mBus.connect("org.bluez", "/", "org.freedesktop.DBus.ObjectManager", "InterfacesRemoved", this, SLOT(InterfacesRemoved(QDBusObjectPath, QStringList)));

    refresh();
}

void BluetoothStatus::serviceUnregistered(const QString& name)
{
    m_adapters.clear();
    update();

    if(mConnected) {
        mConnected = false;
        emit connectedChanged();
    }
}

void BluetoothStatus::refresh()
{
    QDBusInterface remoteOm("org.bluez", "/", "org.freedesktop.DBus.ObjectManager", mBus);
    QDBusPendingCall call = remoteOm.asyncCall("GetManagedObjects");
    QDBusPendingCallWatcher *watcher = new QDBusPendingCallWatcher(call, this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher *w) {
        QDBusMessage reply = w->reply();
        w->deleteLater();
        handleManagedObjects(reply);
    });
}

void BluetoothStatus::handleManagedObjects(const QDBusMessage &reply)
{
    QMap<QString, InterfaceList> objects;

    if (reply.type() == QDBusMessage::ReplyMessage && !reply.arguments().isEmpty()) {
        const QDBusArgument argument = reply.arguments().at(0).value<QDBusArgument>();
        if (argument.currentType() == QDBusArgument::MapType) {
            argument.beginMap();
            while (!argument.atEnd()) {
                    QString key;
                    InterfaceList value;

                    argument.beginMapEntry();
                    argument >> key >> value;
                    argument.endMapEntry();

                    if (value.contains(ADAPTER))
                         mBus.connect("org.bluez", key, "org.freedesktop.DBus.Properties", "PropertiesChanged", this, SLOT(adapterPropertiesChanged(QString, QVariantMap, QStringList, QDBusMessage)));
                    else if (value.contains(DEVICE))
                         mBus.connect("org.bluez", key, "org.freedesktop.DBus.Properties", "PropertiesChanged", this, SLOT(PropertiesChanged(QString, QMap<QString, QVariant>, QStringList)));
                    objects.insert(key, value);
            }
            argument.endMap();
        }
    }

    applyObjects(objects);
}

void BluetoothStatus::applyObjects(const QMap<QString, InterfaceList> &objects)
{
    bool connected = false;
    m_adapters.clear();
    for (auto it = objects.constBegin(); it != objects.constEnd(); ++it) {
        const InterfaceList &value = it.value();
        if (value.contains(ADAPTER)) {
            const QMap<QString, QVariant> properties = value.value(ADAPTER);
            Adapter a;
            a.powered = properties.value("Powered").toBool();
            a.powerState = properties.value("PowerState").toString();
            m_adapters.insert(it.key(), a);
        }
        if (value.contains(DEVICE)) {
            const QMap<QString, QVariant> properties = value.value(DEVICE);
            connected |= properties.value("Connected").toBool();
        }
    }

    update();

    if(connected != mConnected) {
        mConnected = connected;
        emit connectedChanged();
    }
}

void BluetoothStatus::update()
{
    bool powered = false;
    for (const Adapter &a : std::as_const(m_adapters))
        powered |= a.powered;
    // the first adapter (hci0 sorts first), as setPowered drives hci0
    QString state;
    if (!m_adapters.isEmpty()) {
        const Adapter &a = m_adapters.first();
        state = !a.powerState.isEmpty() ? a.powerState : QString::fromLatin1(a.powered ? "on" : "off");
    }

    if(powered != mPowered) {
        mPowered = powered;
        emit poweredChanged();
    }

    if (state != mPowerState) {
        mPowerState = state;
        emit powerStateChanged();
    }
}

void BluetoothStatus::adapterPropertiesChanged(const QString &interface, const QVariantMap &changed,
                                               const QStringList &invalidated, const QDBusMessage &message)
{
    const QString path = message.path();
    if (interface == QLatin1String(ADAPTER) && m_adapters.contains(path)) {
        Adapter &a = m_adapters[path];
        if (changed.contains("Powered"))
            a.powered = changed.value("Powered").toBool();
        if (changed.contains("PowerState"))
            a.powerState = changed.value("PowerState").toString();
        update();
    }
    refresh();
}

void BluetoothStatus::InterfacesAdded(QDBusObjectPath, InterfaceList)
{
    refresh();
}

void BluetoothStatus::InterfacesRemoved(QDBusObjectPath, QStringList)
{
    refresh();
}

void BluetoothStatus::PropertiesChanged(QString, QMap<QString, QVariant>, QStringList)
{
    refresh();
}

bool BluetoothStatus::getPowered()
{
    return mPowered;
}

bool BluetoothStatus::getConnected()
{
    return mConnected;
}

QString BluetoothStatus::powerState() const
{
    return mPowerState;
}

bool BluetoothStatus::turningOn() const
{
    return mPowerState == QLatin1String("off-enabling");
}

bool BluetoothStatus::turningOff() const
{
    return mPowerState == QLatin1String("on-disabling");
}

void BluetoothStatus::setPowered(bool powered)
{
    QDBusInterface serviceManager("org.bluez", "/org/bluez/hci0", "org.bluez.Adapter1", mBus);
    serviceManager.setProperty("Powered", powered);
}
