using Godot;
using Godot.Collections;

public abstract partial class CharacterComponentBase : ComponentBase
{
    public CharacterComponent? character;

    [Export]
    public bool self_driven = true;

    public override void _Ready()
    {
        AutoBindCharacter();
        if (!self_driven)
        {
            SetProcess(false);
            SetPhysicsProcess(false);
        }

        ComponentReady();
    }

    protected void AutoBindCharacter()
    {
        if (Owner is CharacterComponent ownerCharacter)
        {
            character = ownerCharacter;
        }
        else if (GetParent() is CharacterComponent parentCharacter)
        {
            character = parentCharacter;
        }
        else
        {
            GD.PushWarning($"[{Name}] Could not find CharacterComponent owner.");
        }
    }

    public virtual void physics_tick(double delta)
    {
    }

    public virtual void tick(double delta)
    {
    }

    public T? FindComponent<T>() where T : CharacterComponentBase
    {
        if (character == null)
        {
            return null;
        }

        foreach (var child in character.GetComponentsRoot()?.GetChildren() ?? new Array<Node>())
        {
            if (child is T typed)
            {
                return typed;
            }
        }

        return null;
    }

    public CharacterComponentBase? find_component(Script script)
    {
        return character?.get_component(script);
    }
}
