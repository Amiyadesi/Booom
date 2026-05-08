using System.Collections.Generic;
using Godot;

public static class ObservationReceiverSearch
{
    public static IEnumerable<Node> FindReceivers(Node root, StringName methodName)
    {
        if (root.HasMethod(methodName))
        {
            yield return root;
        }

        foreach (var child in root.GetChildren())
        {
            foreach (var receiver in FindReceivers(child, methodName))
            {
                yield return receiver;
            }
        }
    }
}
