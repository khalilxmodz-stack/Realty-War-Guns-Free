using System;
using System.Collections.Concurrent;
using System.Net;
using System.Net.Sockets;
using System.Text;
using System.Threading;
using UnityEngine;
using UnityEngine.UI;

public class NetworkBattleController : MonoBehaviour
{
    private const int Port = 47777;
    private const int MaxPacketBytes = 1024;
    private const float HeartbeatInterval = 1f;
    private const float StateInterval = 0.1f;
    private const float TimeoutSeconds = 6f;
    private const int ShotDamage = 10;

    [Serializable] private class Packet
    {
        public string type;
        public int hostHealth;
        public int clientHealth;
        public int damage;
    }

    private struct Incoming
    {
        public Packet packet;
        public IPEndPoint endpoint;
    }

    [SerializeField] private InputField hostAddressInput;
    [SerializeField] private Text networkStatusText;
    [SerializeField] private Text healthText;
    [SerializeField] private Text opponentHealthText;

    private readonly ConcurrentQueue<Incoming> incoming = new ConcurrentQueue<Incoming>();
    private UdpClient udp;
    private Thread receiveThread;
    private IPEndPoint hostEndpoint;
    private IPEndPoint clientEndpoint;
    private bool isHost;
    private bool connected;
    private volatile bool receiveRunning;
    private float nextHeartbeat;
    private float nextState;
    private float lastPacketTime;
    private float nextClientDamageTime;
    private int localHealth = 100;
    private int opponentHealth = 100;
    private string status = "LAN: OFFLINE";

    private void Start() { RefreshHud(); }

    private void Update()
    {
        Incoming item;
        while (incoming.TryDequeue(out item)) ProcessPacket(item);

        float now = Time.realtimeSinceStartup;
        if (udp != null && !isHost && now >= nextHeartbeat)
        {
            if (!connected)
                SendPacket(new Packet { type = "HELLO" }, hostEndpoint);
            else
                SendPacket(new Packet { type = "PING" }, hostEndpoint);
            nextHeartbeat = now + HeartbeatInterval;
        }

        if (udp != null && isHost && connected && now >= nextState)
        {
            SendState();
            nextState = now + StateInterval;
        }

        if (connected && now - lastPacketTime > TimeoutSeconds)
        {
            connected = false;
            status = isHost ? "HOST: WAITING FOR PLAYER" : "LAN: CONNECTION LOST";
            if (isHost) clientEndpoint = null;
            RefreshHud();
        }
    }

    public void StartHost()
    {
        StopNetwork();
        try
        {
            udp = new UdpClient(Port);
            isHost = true;
            localHealth = 100;
            opponentHealth = 100;
            status = "HOST: WAITING ON PORT " + Port;
            StartReceiver();
            RefreshHud();
        }
        catch (Exception ex)
        {
            status = "HOST ERROR: " + ex.Message;
            StopNetwork();
            RefreshHud();
        }
    }

    public void JoinHost()
    {
        string address = hostAddressInput != null ? hostAddressInput.text.Trim() : "";
        IPAddress parsed;
        if (!IPAddress.TryParse(address, out parsed) || parsed.AddressFamily != AddressFamily.InterNetwork)
        {
            status = "ENTER HOST IPv4";
            RefreshHud();
            return;
        }

        StopNetwork();
        try
        {
            hostEndpoint = new IPEndPoint(parsed, Port);
            udp = new UdpClient(0);
            isHost = false;
            localHealth = 100;
            opponentHealth = 100;
            status = "CONNECTING TO " + address;
            nextHeartbeat = 0f;
            StartReceiver();
            RefreshHud();
        }
        catch (Exception ex)
        {
            status = "JOIN ERROR: " + ex.Message;
            StopNetwork();
            RefreshHud();
        }
    }

    public void Disconnect()
    {
        if (udp != null && connected)
        {
            IPEndPoint target = isHost ? clientEndpoint : hostEndpoint;
            if (target != null) SendPacket(new Packet { type = "BYE" }, target);
        }
        StopNetwork();
        status = "LAN: OFFLINE";
        RefreshHud();
    }

    public void RegisterLocalShot()
    {
        if (!connected || udp == null) return;
        if (isHost)
        {
            opponentHealth = Mathf.Max(0, opponentHealth - ShotDamage);
            RefreshHud();
            SendState();
        }
        else
            SendPacket(new Packet { type = "FIRE", damage = ShotDamage }, hostEndpoint);
    }

    private void ProcessPacket(Incoming entry)
    {
        Packet packet = entry.packet;
        if (packet == null || udp == null) return;

        if (isHost)
        {
            if (packet.type == "HELLO")
            {
                if (connected && clientEndpoint != null &&
                    !clientEndpoint.Equals(entry.endpoint))
                    return;

                clientEndpoint = entry.endpoint;
                connected = true;
                lastPacketTime = Time.realtimeSinceStartup;
                status = "HOST: PLAYER CONNECTED";
                SendPacket(new Packet { type = "WELCOME", hostHealth = localHealth,
                    clientHealth = opponentHealth }, clientEndpoint);
                SendState();
                RefreshHud();
                return;
            }

            if (!connected || clientEndpoint == null || !clientEndpoint.Equals(entry.endpoint))
                return;

            lastPacketTime = Time.realtimeSinceStartup;
            if (packet.type == "PING") SendState();
            else if (packet.type == "FIRE")
            {
                localHealth = Mathf.Max(0, localHealth - Mathf.Clamp(packet.damage, 1, 25));
                RefreshHud();
                SendState();
            }
            else if (packet.type == "BYE")
            {
                connected = false;
                clientEndpoint = null;
                status = "HOST: PLAYER LEFT";
                RefreshHud();
            }
        }
        else
        {
            if (hostEndpoint == null || !hostEndpoint.Equals(entry.endpoint)) return;
            if (packet.type == "WELCOME" || packet.type == "STATE")
            {
                connected = true;
                lastPacketTime = Time.realtimeSinceStartup;
                localHealth = Mathf.Clamp(packet.clientHealth, 0, 100);
                opponentHealth = Mathf.Clamp(packet.hostHealth, 0, 100);
                status = "LAN: CONNECTED";
                RefreshHud();
            }
            else if (packet.type == "BYE")
            {
                connected = false;
                status = "LAN: HOST LEFT";
                RefreshHud();
            }
        }
    }

    private void SendState()
    {
        if (!isHost || !connected || clientEndpoint == null) return;
        SendPacket(new Packet { type = "STATE", hostHealth = localHealth,
            clientHealth = opponentHealth }, clientEndpoint);
    }

    private void SendPacket(Packet packet, IPEndPoint endpoint)
    {
        if (udp == null || endpoint == null) return;
        try
        {
            byte[] bytes = Encoding.UTF8.GetBytes(JsonUtility.ToJson(packet));
            if (bytes.Length <= MaxPacketBytes) udp.Send(bytes, bytes.Length, endpoint);
        }
        catch (SocketException)
        {
            status = "LAN: SEND FAILED";
            RefreshHud();
        }
        catch (ObjectDisposedException) { }
    }

    private void StartReceiver()
    {
        receiveRunning = true;
        receiveThread = new Thread(ReceiveLoop);
        receiveThread.IsBackground = true;
        receiveThread.Name = "KIX LAN UDP Receiver";
        receiveThread.Start();
    }

    private void ReceiveLoop()
    {
        while (receiveRunning)
        {
            try
            {
                IPEndPoint remote = new IPEndPoint(IPAddress.Any, 0);
                byte[] bytes = udp.Receive(ref remote);
                if (bytes == null || bytes.Length == 0 || bytes.Length > MaxPacketBytes) continue;
                Packet packet = JsonUtility.FromJson<Packet>(Encoding.UTF8.GetString(bytes));
                if (packet != null) incoming.Enqueue(new Incoming { packet = packet, endpoint = remote });
            }
            catch (SocketException) { if (!receiveRunning) break; }
            catch (ObjectDisposedException) { break; }
            catch (Exception) { /* Ignore malformed datagrams and keep listening. */ }
        }
    }

    private void RefreshHud()
    {
        if (networkStatusText != null) networkStatusText.text = status;
        if (healthText != null) healthText.text = "YOU  HP " + localHealth.ToString("000");
        if (opponentHealthText != null)
            opponentHealthText.text = connected ? "OPPONENT  HP " + opponentHealth.ToString("000") : "OPPONENT  --";
    }

    private void StopNetwork()
    {
        receiveRunning = false;
        if (udp != null) { try { udp.Close(); } catch { } udp = null; }
        if (receiveThread != null && receiveThread.IsAlive) receiveThread.Join(300);
        receiveThread = null;
        connected = false;
        clientEndpoint = null;
        hostEndpoint = null;
        Incoming ignored;
        while (incoming.TryDequeue(out ignored)) { }
    }

    private void OnApplicationQuit() { StopNetwork(); }
    private void OnDestroy() { StopNetwork(); }
}
