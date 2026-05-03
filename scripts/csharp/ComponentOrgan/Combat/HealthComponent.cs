using Godot;

[GlobalClass]
public partial class HealthComponent : CharacterComponentBase
{
    [Signal] public delegate void health_changedEventHandler(int currentHealth, int maxHealth);
    [Signal] public delegate void damagedEventHandler(int amount, int currentHealth, int maxHealth);
    [Signal] public delegate void healedEventHandler(int amount, int currentHealth, int maxHealth);
    [Signal] public delegate void diedEventHandler();

    [Export] public int max_health = 10;
    [Export] public int current_health = 10;

    protected override void ComponentReady()
    {
        max_health = Mathf.Max(max_health, 1);
        current_health = Mathf.Clamp(current_health, 0, max_health);
        EmitHealthChanged();
    }

    public void set_max_health(int value, bool refill_current = false)
    {
        max_health = Mathf.Max(value, 1);
        current_health = refill_current ? max_health : Mathf.Clamp(current_health, 0, max_health);
        EmitHealthChanged();
    }

    public void set_health(int value)
    {
        current_health = Mathf.Clamp(value, 0, max_health);
        EmitHealthChanged();
        if (current_health <= 0)
        {
            EmitSignal(SignalName.died);
        }
    }

    public void damage(int amount)
    {
        if (amount <= 0)
        {
            return;
        }

        current_health = Mathf.Clamp(current_health - amount, 0, max_health);
        EmitSignal(SignalName.damaged, amount, current_health, max_health);
        EmitHealthChanged();
        if (current_health <= 0)
        {
            EmitSignal(SignalName.died);
        }
    }

    public void heal(int amount)
    {
        if (amount <= 0)
        {
            return;
        }

        current_health = Mathf.Clamp(current_health + amount, 0, max_health);
        EmitSignal(SignalName.healed, amount, current_health, max_health);
        EmitHealthChanged();
    }

    public void revive(bool fill_to_max = true)
    {
        current_health = fill_to_max ? max_health : Mathf.Max(current_health, 1);
        EmitHealthChanged();
    }

    private void EmitHealthChanged()
    {
        EmitSignal(SignalName.health_changed, current_health, max_health);
    }

    public override Godot.Collections.Dictionary get_component_data()
    {
        return new Godot.Collections.Dictionary
        {
            ["enabled"] = enabled,
            ["max_health"] = max_health,
            ["current_health"] = current_health,
        };
    }
}
