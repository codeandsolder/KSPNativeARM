using System;
using System.IO;
using System.Linq;
using Mono.Cecil;
using Mono.Cecil.Cil;

if (Args.Count != 2)
{
    Console.Error.WriteLine("usage: csi /r:/path/to/Mono.Cecil.dll tools/patch-legacy-metadata.csx input.dll output.dll");
    Environment.Exit(64);
}

string input = Path.GetFullPath(Args[0]);
string output = Path.GetFullPath(Args[1]);
if (!File.Exists(input) || input == output)
    Fail("input must exist and output must be a different path");

var resolver = new DefaultAssemblyResolver();
resolver.AddSearchDirectory(Path.GetDirectoryName(input));
var reader = new ReaderParameters { AssemblyResolver = resolver };
AssemblyDefinition assembly = AssemblyDefinition.ReadAssembly(input, reader);
string oldName;
string newName;
string typeName;

switch (assembly.Name.Name)
{
    case "0Harmony":
        typeName = "MonoMod.Utils.Cil.CecilILGenerator";
        oldName = "<IL>k__BackingField";
        newName = "IL";
        break;
    case "Assembly-CSharp":
        typeName = "BaseField`1";
        oldName = "m_OnValueModified";
        newName = "OnValueModified";
        break;
    default:
        Fail("assembly has no audited legacy metadata mapping: " + assembly.Name.Name);
        return;
}

TypeDefinition type = assembly.MainModule.Types.SingleOrDefault(item => item.FullName == typeName);
if (type == null)
    Fail(typeName + " was not found");
FieldDefinition field = type.Fields.SingleOrDefault(item => item.Name == oldName);
if (field == null)
    Fail(type.Fields.Any(item => item.Name == newName)
        ? "legacy field already exists: " + typeName + "." + newName
        : "expected field was not found: " + typeName + "." + oldName);

field.Name = newName;
foreach (TypeDefinition owner in assembly.MainModule.Types.SelectMany(item => Flatten(item)))
{
    foreach (MethodDefinition method in owner.Methods.Where(item => item.HasBody))
    {
        foreach (Instruction instruction in method.Body.Instructions)
        {
            FieldReference reference = instruction.Operand as FieldReference;
            if (reference != null && reference.Name == oldName &&
                reference.DeclaringType.GetElementType().FullName == typeName)
                reference.Name = newName;
        }
    }
}
assembly.Write(output);

AssemblyDefinition check = AssemblyDefinition.ReadAssembly(output, reader);
type = check.MainModule.Types.Single(item => item.FullName == typeName);
if (type.Fields.Count(item => item.Name == newName) != 1 || type.Fields.Any(item => item.Name == oldName))
    Fail("patched assembly did not retain the legacy field name");
if (check.MainModule.Types.SelectMany(item => Flatten(item)).SelectMany(item => item.Methods)
    .Where(item => item.HasBody).SelectMany(item => item.Body.Instructions)
    .Select(item => item.Operand as FieldReference).Any(reference => reference != null &&
        reference.Name == oldName && reference.DeclaringType.GetElementType().FullName == typeName))
    Fail("patched assembly retained an old generic field reference");

Console.WriteLine(assembly.Name.Name + ": " + typeName + "." + oldName + " -> " + newName);
Console.WriteLine(output);

System.Collections.Generic.IEnumerable<TypeDefinition> Flatten(TypeDefinition type)
{
    yield return type;
    foreach (TypeDefinition nested in type.NestedTypes)
        foreach (TypeDefinition item in Flatten(nested))
            yield return item;
}

void Fail(string message)
{
    Console.Error.WriteLine(message);
    Environment.Exit(1);
}
