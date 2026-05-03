using System;
using Godot;
using Godot.Collections;

public abstract partial class ComponentBase : Node
{
    [Signal]
    public delegate void enabled_changedEventHandler(bool isEnabled);

    public event Action<bool>? EnabledChangedEvent;

    private bool _enabled = true;

    [Export]
    public bool enabled
    {
        get => _enabled;
        set
        {
            if (_enabled == value)
            {
                return;
            }

            _enabled = value;
            EmitSignal(SignalName.enabled_changed, _enabled);
            EnabledChangedEvent?.Invoke(_enabled);
            if (_enabled)
            {
                OnEnable();
            }
            else
            {
                OnDisable();
            }
        }
    }

    public override void _Ready()
    {
        ComponentReady();
    }

    protected virtual void ComponentReady()
    {
    }

    protected virtual void OnEnable()
    {
    }

    protected virtual void OnDisable()
    {
    }

    public virtual Dictionary get_component_data()
    {
        return new Dictionary { ["enabled"] = enabled };
    }

    public Node? find_sibling_by_class(StringName className)
    {
        var searchRoot = Owner ?? GetParent();
        if (searchRoot == null)
        {
            return null;
        }

        foreach (var child in searchRoot.GetChildren())
        {
            if (child == this)
            {
                continue;
            }

            if (child.GetType().Name == className.ToString() || child.IsClass(className.ToString()))
            {
                return child;
            }
        }

        return null;
    }
}
