using System;
using System.Collections.Generic;
using Godot;

[GlobalClass]
public partial class PolygonBossAudioHooks : Node
{
    private readonly Dictionary<StringName, Callable> _connections = new();
    private Node? _boss;

    public override void _Ready()
    {
        _boss = GetParent();
        ConnectBossSignal("boss_appeared", OnBossAppeared);
        ConnectBossSignal("boss_pre_attack", OnBossPreAttack);
        ConnectBossSignal("boss_dash_started", OnBossDashStarted);
        ConnectBossSignal("boss_laser_started", OnBossLaserStarted);
        ConnectBossSignal("boss_death_started", OnBossDeathStarted);
    }

    public override void _ExitTree()
    {
        if (_boss != null && GodotObject.IsInstanceValid(_boss))
        {
            foreach (var (signalName, callable) in _connections)
            {
                if (_boss.IsConnected(signalName, callable))
                {
                    _boss.Disconnect(signalName, callable);
                }
            }
        }

        _connections.Clear();
        _boss = null;
    }

    private void ConnectBossSignal(StringName signalName, Action handler)
    {
        if (_boss == null || !_boss.HasSignal(signalName))
        {
            return;
        }

        var callable = Callable.From(handler);
        _connections[signalName] = callable;
        if (!_boss.IsConnected(signalName, callable))
        {
            _boss.Connect(signalName, callable);
        }
    }

    private static void OnBossAppeared()
    {
        AudioCues.Play(AudioCue.BossAppear);
    }

    private static void OnBossPreAttack()
    {
        AudioCues.Play(AudioCue.BossPreAttack);
    }

    private static void OnBossDashStarted()
    {
        AudioCues.Play(AudioCue.BossDash);
    }

    private static void OnBossLaserStarted()
    {
        AudioCues.Play(AudioCue.BossLaser);
    }

    private async void OnBossDeathStarted()
    {
        AudioCues.Play(AudioCue.BossDeath1);

        var tree = GetTree();
        if (tree == null)
        {
            return;
        }

        await ToSignal(tree.CreateTimer(0.35), SceneTreeTimer.SignalName.Timeout);
        if (GodotObject.IsInstanceValid(this) && IsInsideTree())
        {
            AudioCues.Play(AudioCue.BossDeath2);
        }
    }
}
