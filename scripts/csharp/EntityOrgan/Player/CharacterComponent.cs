using System.Collections.Generic;
using Godot;
using Godot.Collections;

public partial class CharacterComponent : CharacterBody2D
{
    [Signal]
    public delegate void heading_changedEventHandler(Vector2 newHeading);

    public Node2D? body;
    public Node? components;

    private Vector2 _heading = Vector2.Right;
    private readonly Godot.Collections.Dictionary<string, CharacterComponentBase> _componentCache = new();
    private readonly List<CharacterComponentBase> _componentsListCache = new();
    private bool _componentsCacheDirty = true;

    public Vector2 heading
    {
        get => _heading;
        set
        {
            if (_heading == value)
            {
                return;
            }

            _heading = value;
            EmitSignal(SignalName.heading_changed, _heading);
            _update_body_scale();
        }
    }

    public bool is_paused = false;

    public override void _Ready()
    {
        body = GetNodeOrNull<Node2D>("%Body");
        components = GetNodeOrNull<Node>("Components");
        SetupComponentWatchers();
        RefreshComponentsCache();
    }

    public Node? GetComponentsRoot() => components;

    protected void SetupComponentWatchers()
    {
        if (components == null)
        {
            return;
        }

        components.ChildEnteredTree += OnComponentsChanged;
        components.ChildExitingTree += OnComponentsChanged;
    }

    private void OnComponentsChanged(Node node)
    {
        _componentsCacheDirty = true;
        _componentCache.Clear();
    }

    protected void RefreshComponentsCache()
    {
        _componentsListCache.Clear();
        if (components == null)
        {
            _componentsCacheDirty = false;
            return;
        }

        foreach (var child in components.GetChildren())
        {
            if (child is CharacterComponentBase component)
            {
                _componentsListCache.Add(component);
            }
        }

        _componentsCacheDirty = false;
    }

    public T? GetComponent<T>() where T : CharacterComponentBase
    {
        if (_componentsCacheDirty)
        {
            RefreshComponentsCache();
        }

        foreach (var component in _componentsListCache)
        {
            if (component is T typed)
            {
                return typed;
            }
        }

        return null;
    }

    public CharacterComponentBase? get_component(Script script)
    {
        if (components == null)
        {
            return null;
        }

        if (_componentsCacheDirty)
        {
            RefreshComponentsCache();
        }

        var typeName = ScriptPathToTypeName(script.ResourcePath);
        if (_componentCache.TryGetValue(typeName, out var cached) && GodotObject.IsInstanceValid(cached))
        {
            return cached;
        }

        foreach (var child in _componentsListCache)
        {
            if (child.GetType().Name == typeName)
            {
                _componentCache[typeName] = child;
                return child;
            }
        }

        return null;
    }

    public Array<CharacterComponentBase> get_all_components(Node? parent)
    {
        if (parent == components)
        {
            if (_componentsCacheDirty)
            {
                RefreshComponentsCache();
            }

            var cached = new Array<CharacterComponentBase>();
            foreach (var component in _componentsListCache)
            {
                cached.Add(component);
            }
            return cached;
        }

        var result = new Array<CharacterComponentBase>();
        if (parent == null)
        {
            return result;
        }

        foreach (var child in parent.GetChildren())
        {
            if (child is CharacterComponentBase component)
            {
                result.Add(component);
            }
        }

        return result;
    }

    public Godot.Collections.Dictionary get_all_component_data()
    {
        var data = new Dictionary();
        foreach (var component in get_all_components(components))
        {
            data[component.Name] = component.get_component_data();
        }
        return data;
    }

    public override void _Process(double delta)
    {
        foreach (var component in get_all_components(components))
        {
            if (!component.self_driven)
            {
                component.tick(delta);
            }
        }
    }

    public override void _PhysicsProcess(double delta)
    {
        foreach (var component in get_all_components(components))
        {
            if (!component.self_driven)
            {
                component.physics_tick(delta);
            }
        }

        MoveAndSlide();
        AutoUpdateHeading();
    }

    protected virtual void AutoUpdateHeading()
    {
        if (Mathf.Abs(Velocity.X) > 1.0f)
        {
            heading = Velocity.X > 0.0f ? Vector2.Right : Vector2.Left;
        }
    }

    public virtual void _update_body_scale()
    {
        if (body == null)
        {
            return;
        }

        var scale = body.Scale;
        scale.X = heading == Vector2.Left ? -Mathf.Abs(scale.X) : Mathf.Abs(scale.X);
        body.Scale = scale;
    }

    public void set_paused(bool paused)
    {
        is_paused = paused;
        foreach (var component in get_all_components(components))
        {
            component.enabled = !paused;
        }

        if (!paused)
        {
            GetNodeOrNull<Node>("StateCoordinator")?.Call("reset_runtime_state");
        }
    }

    public void freeze()
    {
        Velocity = Vector2.Zero;
        set_paused(true);
    }

    private static string ScriptPathToTypeName(string path)
    {
        var fileName = path.GetFile().GetBaseName();
        if (!fileName.Contains("_"))
        {
            return fileName;
        }

        var parts = fileName.Split('_');
        var result = string.Empty;
        foreach (var part in parts)
        {
            if (part.Length == 0)
            {
                continue;
            }

            result += char.ToUpperInvariant(part[0]) + part.Substring(1);
        }
        return result;
    }
}
