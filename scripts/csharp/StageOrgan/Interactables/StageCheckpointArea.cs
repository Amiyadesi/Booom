using Godot;

[GlobalClass]
public partial class StageCheckpointArea : Area2D
{
    [Export]
    public StringName checkpoint_id = new("checkpoint");

    [Export]
    public int level_id = 0;

    [Export]
    public Vector2 save_offset = Vector2.Zero;

    [Export]
    public NodePath safe_spawn_path = new("");

    public int trigger_count = 0;

    public override void _Ready()
    {
        BodyEntered += _on_body_entered;
    }

    public void _on_body_entered(Node2D body)
    {
        if (body is not PlayerComponent && !body.IsInGroup("player"))
        {
            return;
        }

        var checkpointPosition = ResolveCheckpointPosition(body);
        GdAccess.SetPlayerSavedPosition(checkpointPosition);

        var levelModule = GdAccess.LevelModule;
        if (levelModule != null)
        {
            trigger_count = levelModule.Call("record_checkpoint", _resolve_level_id(), checkpoint_id, checkpointPosition).AsInt32();
        }
    }

    public int _resolve_level_id()
    {
        if (level_id != 0)
        {
            return level_id;
        }

        return GdAccess.LevelModule?.Get("current_level_id").AsInt32() ?? 0;
    }

    public Vector2 ResolveCheckpointPosition(Node2D body)
    {
        if (!safe_spawn_path.IsEmpty)
        {
            var safeSpawn = GetNodeOrNull<Node2D>(safe_spawn_path);
            if (safeSpawn != null)
            {
                return safeSpawn.GlobalPosition;
            }
        }

        return body.GlobalPosition + save_offset;
    }
}
