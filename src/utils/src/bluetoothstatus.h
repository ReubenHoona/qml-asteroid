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

#include <QObject>
#include <QMap>
#include <QString>
#include <QVariant>
#include <QStringList>
#include <QDBusObjectPath>
#include <QDBusConnection>
#include <QDBusServiceWatcher>
#include <QDBusMessage>

typedef QMap<QString, QMap<QString, QVariant>> InterfaceList;
Q_DECLARE_METATYPE(InterfaceList)

/*
 * BlueZ's adapter and devices on the system bus.
 * powered: an adapter is powered (Adapter1.Powered). connected: a device is connected (Device1.Connected).
 * powerState (R23-D, R19-B L2): the first adapter's Adapter1.PowerState (BlueZ 5.66 and later): "on", "off",
 * "off-enabling" (turning on), "on-disabling" (turning off) or "off-blocked" (rfkill); "on" or "off" from
 * Powered with an older BlueZ; "" with no adapter. turningOn and turningOff: the two turning states, whoever
 * started the change (Settings, the Quick Settings tile, airplane mode). A PropertiesChanged of the adapter
 * sets them at once (a turning state lasts a moment; the GetManagedObjects round trip could miss it).
 */
class BluetoothStatus : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool powered READ getPowered WRITE setPowered NOTIFY poweredChanged)
    Q_PROPERTY(bool connected READ getConnected NOTIFY connectedChanged)
    Q_PROPERTY(QString powerState READ powerState NOTIFY powerStateChanged)
    Q_PROPERTY(bool turningOn READ turningOn NOTIFY powerStateChanged)
    Q_PROPERTY(bool turningOff READ turningOff NOTIFY powerStateChanged)

public:
    BluetoothStatus(QObject *parent = 0);
    void setPowered(bool);
    bool getPowered();
    bool getConnected();
    QString powerState() const;
    bool turningOn() const;
    bool turningOff() const;

public slots:
    void serviceRegistered(const QString& name);
    void serviceUnregistered(const QString& name);
    void InterfacesAdded(QDBusObjectPath, InterfaceList);
    void InterfacesRemoved(QDBusObjectPath, QStringList);
    void PropertiesChanged(QString, QMap<QString, QVariant>, QStringList);

signals:
    void connectedChanged();
    void poweredChanged();
    void powerStateChanged();

private slots:
    // PropertiesChanged of an adapter: its Powered and PowerState at once, then a refresh
    void adapterPropertiesChanged(const QString &interface, const QVariantMap &changed,
                                  const QStringList &invalidated, const QDBusMessage &message);

private:
    friend class TestBluetoothStatus;
    struct Adapter {
        bool powered = false;
        QString powerState;   // "" when BlueZ has no PowerState
    };

    // Asynchronously fetch the BlueZ object tree and recompute powered/connected
    // from a single GetManagedObjects reply, off the GUI thread.
    void refresh();
    void handleManagedObjects(const class QDBusMessage &reply);
    // the parsed object tree (path -> interfaces -> properties): the adapters, connected, and the signals
    void applyObjects(const QMap<QString, InterfaceList> &objects);
    // powered and powerState from m_adapters
    void update();

    bool mConnected, mPowered;
    QString mPowerState;
    QMap<QString, Adapter> m_adapters;
    QDBusConnection mBus;
    QDBusServiceWatcher *mWatcher;
};
