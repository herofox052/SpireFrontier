using System.Runtime.InteropServices;
using RandomNumberGenerator = System.Security.Cryptography.RandomNumberGenerator;
using Godot;
using MegaCrit.Sts2.Core.Platform.Steam;
using Steamworks;
using Dict = Godot.Collections.Dictionary;
using State = Steamworks.ESteamNetworkingConnectionState;
using Sockets = Steamworks.SteamNetworkingSockets;

namespace SpireFrontier;

// Borrow the game's initialized Steam client and callback pump. No Steam lobby,
// rich presence changes or port zero (reserved by the game's own multiplayer).
internal sealed class SteamExpedition : IDisposable
{
    private const string Prefix = "--sf-join=";
    private const int Port = 28742;
    private readonly CanvasLayer view;
    // One independently authenticated Steam socket per invited friend. The
    // root channel also receives join requests. Only it reads launch arguments.
    private readonly int channel;
    private int destination=1;
    private readonly Dictionary<int,SteamExpedition> additional=[];
    private readonly Callback<GameRichPresenceJoinRequested_t>? invitations;
    private readonly Callback<SteamNetConnectionStatusChangedCallback_t>? changes;
    private HSteamListenSocket listener;
    private HSteamNetConnection connection;
    private CSteamID partner;
    private CSteamID pending;
    private string ticket = "";
    private bool connected;
    private string failure = "";
    private readonly IntPtr[] messages = new IntPtr[12];

    private static bool Online => SteamInitializer.Initialized && SteamUser.BLoggedOn();
    private static bool Friend(CSteamID id) => id.IsValid() &&
        SteamFriends.GetFriendRelationship(id)==EFriendRelationship.k_EFriendRelationshipFriend;
    private static string Name(CSteamID id) => SteamFriends.GetFriendPersonaName(id).Replace('\n',' ').Replace('\r',' ');
    private static Dict Error(string why) => new() {["error"]=why};

    internal SteamExpedition(CanvasLayer overlay,int seat=1)
    {
        view=overlay;
        channel=seat;
        if (!SteamInitializer.Initialized) return;
        changes=new Callback<SteamNetConnectionStatusChangedCallback_t>(OnChange);
        if(seat!=1)return;
        invitations=new Callback<GameRichPresenceJoinRequested_t>(invite =>
            ReceiveInvitation(invite.m_rgchConnect, invite.m_steamIDFriend));
        foreach(var arg in OS.GetCmdlineArgs().Concat(OS.GetCmdlineUserArgs()))
            if(arg.StartsWith(Prefix,StringComparison.Ordinal)) ReceiveInvitation(arg, default);
    }

    private void ReceiveInvitation(string launch, CSteamID sender)
    {
        if(!launch.StartsWith(Prefix,StringComparison.Ordinal) || !Online) return;
        var halves=launch[Prefix.Length..].Split('-');
        if(halves.Length!=3 || !int.TryParse(halves[2],out var seat) || seat is <1 or >3 || halves[1].Length!=32 || !halves[1].All(Uri.IsHexDigit) ||
           !ulong.TryParse(halves[0],out var uid))return;
        var id=new CSteamID(uid);
        if((sender.IsValid() && sender!=id) || !Friend(id))return;
        destination=seat;
        pending=id;
        ticket=halves[1];
        if(GodotObject.IsInstanceValid(view)) view.CallDeferred("steam_invited",Name(id));
    }

    private void OnChange(SteamNetConnectionStatusChangedCallback_t update)
    {
        var info=update.m_info;
        var handle=update.m_hConn;
        if(listener!=default && info.m_hListenSocket==listener &&
            info.m_eState==State.k_ESteamNetworkingConnectionState_Connecting)
        {
            if(connection!=default || info.m_identityRemote.GetSteamID()!=partner || !Friend(partner))
            {
                Sockets.CloseConnection(handle,1000,"Invitation required",false);
                return;
            }
            connection=handle;
            if(Sockets.AcceptConnection(handle)!=EResult.k_EResultOK)failure="Steam 无法接受连接，请重新邀请。";
        }
        if(connection==default || handle!=connection) return;
        switch(info.m_eState)
        {
            case State.k_ESteamNetworkingConnectionState_Connected:
                if(info.m_identityRemote.GetSteamID()!=partner) failure="Steam 好友身份不符。";
                else connected=true;
                break;
            case State.k_ESteamNetworkingConnectionState_ClosedByPeer:
            case State.k_ESteamNetworkingConnectionState_ProblemDetectedLocally:
                failure="Steam 连接已断开，可继续探索，回营后可重新邀请。";
                break;
        }
    }

    private static Dict ListFriends()
    {
        var list=new Godot.Collections.Array();
        const EFriendFlags mask=EFriendFlags.k_EFriendFlagImmediate;
        int count=SteamFriends.GetFriendCount(mask);
        for(int i=0;i<count;i++)
        {
            var id=SteamFriends.GetFriendByIndex(i,mask);
            if(!Friend(id) || SteamFriends.GetFriendPersonaState(id)==EPersonaState.k_EPersonaStateOffline)continue;
            var playing=SteamFriends.GetFriendGamePlayed(id,out var match) &&
                match.m_gameID.AppID()==SteamUtils.GetAppID();
            list.Add(new Dict {["id"]=id.m_SteamID.ToString(),["name"]=Name(id),["playing"]=playing});
        }
        return new Dict {["friends"]=list};
    }

    private Dict Host(string friend)
    {
        if(!ulong.TryParse(friend,out var uid) || !Friend(new CSteamID(uid)))return Error("好友不可用，请刷新好友列表。");
        Close();
        partner=new CSteamID(uid);
        listener=Sockets.CreateListenSocketP2P(Port+channel-1,0,Array.Empty<SteamNetworkingConfigValue_t>());
        if(listener==default)return Error("Steam 房间创建失败，请稍后重试。");
        var token=Convert.ToHexString(RandomNumberGenerator.GetBytes(16));
        var connect=Prefix+SteamUser.GetSteamID().m_SteamID+"-"+token+"-"+channel;
        if(!SteamFriends.InviteUserToGame(partner,connect))
        {
            Close();
            return Error("Steam 邀请未发出，请检查好友状态。");
        }
        return new Dict {["name"]=Name(partner),["token"]=token};
    }

    private Dict Join()
    {
        if(ticket.Length==0 || !Friend(pending))return Error("请先接受 Steam 好友的远征邀请。");
        Close();
        partner=pending;
        var remote=new SteamNetworkingIdentity();
        remote.SetSteamID(partner);
        connection=Sockets.ConnectP2P(ref remote,Port+destination-1,0,Array.Empty<SteamNetworkingConfigValue_t>());
        if(connection==default)return Error("Steam 连接失败，请房主重新邀请。");
        var token=ticket;
        ticket="";
        pending=default;
        return new Dict {["name"]=Name(partner),["token"]=token};
    }

    private Dict Send(byte[] data)
    {
        if(!connected || data.Length<5 || data.Length>1048580)return Error("Steam 连接不可用。");
        var pin=GCHandle.Alloc(data,GCHandleType.Pinned);
        try
        {
            for(int at=0;at<data.Length;at+=65536)
            {
                var size=(uint)Math.Min(65536,data.Length-at);
                var result=Sockets.SendMessageToConnection(connection,pin.AddrOfPinnedObject()+at,size,
                    Constants.k_nSteamNetworkingSend_Reliable,out _);
                if(result!=EResult.k_EResultOK)return Error("Steam 数据未送达，已断开连接。");
            }
        }
        finally {pin.Free();}
        return new Dict();
    }

    private Dict Poll()
    {
        if(failure!="")return Error(failure);
        if(!connected)return new Dict {["state"]=connection==default?"waiting":"connecting"};
        int count=Sockets.ReceiveMessagesOnConnection(connection,messages,messages.Length);
        if(count<0)return Error("Steam 已断开连接。");
        var chunks=new Godot.Collections.Array();
        try
        {
            for(int i=0;i<count;i++)
            {
                var msg=SteamNetworkingMessage_t.FromIntPtr(messages[i]);
                if(msg.m_conn!=connection || msg.m_cbSize is <=0 or >65536)return Error("联机数据大小异常。");
                var bytes=new byte[msg.m_cbSize];
                Marshal.Copy(msg.m_pData,bytes,0,bytes.Length);
                chunks.Add(bytes);
            }
        }
        finally {for(int i=0;i<count;i++)SteamNetworkingMessage_t.Release(messages[i]);}
        return new Dict {["state"]="connected",["chunks"]=chunks};
    }

    internal Dict Request(string op,string arg,byte[] data)
    {
        try
        {
            if(op.Length>2 && op[^2]=='@' && op[^1] is '2' or '3' && channel==1)
            {
                int seat=op[^1]-'0';
                if(!additional.TryGetValue(seat,out var peer))
                    additional.Add(seat,peer=new SteamExpedition(view,seat));
                return peer.Request(op[..^2],arg,data);
            }
            if(op=="close"){Close();return new Dict();}
            if(!Online)return Error("Steam 未连接。请从 Steam 启动游戏并登录好友服务。");
            return op switch
            {
                "friends"=>ListFriends(), "invite"=>Host(arg), "join"=>Join(),
                "poll"=>Poll(), "send"=>Send(data), _=>Error("未知的 Steam 操作。")
            };
        }
        catch(Exception e)
        {
            GD.PrintErr("[SpireFrontier] Steam "+op+" "+e.GetType().Name);
            return Error("Steam 服务暂不可用，请稍后重试。");
        }
    }

    private void Close()
    {
        var conn=connection;
        var listen=listener;
        connection=default;
        listener=default;
        connected=false;
        partner=default;
        failure="";
        if(!SteamInitializer.Initialized)return;
        if(conn!=default)Sockets.CloseConnection(conn,1000,"Expedition ended",false);
        if(listen!=default)Sockets.CloseListenSocket(listen);
    }

    public void Dispose()
    {
        Close();
        foreach(var stream in additional.Values)stream.Dispose();
        additional.Clear();
        invitations?.Dispose();
        changes?.Dispose();
    }
}
