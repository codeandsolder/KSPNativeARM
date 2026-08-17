public sealed class RecoveredVectorObject2D : Vectrosity.VectorObject2D
{
    public Vectrosity.VectorLine recoveredVectorLine;

    private void Awake() => base.vectorLine = recoveredVectorLine;
}
