using System;
using System.IO;
using System.Linq;
using Mono.Cecil;

if (Args.Count < 2)
{
    Console.Error.WriteLine("usage: csi /r:/path/to/Mono.Cecil.dll stamp-shabby-arm-version.csx input.dll output.dll [dependency-directory ...]");
    Environment.Exit(64);
}

string input = Path.GetFullPath(Args[0]);
string output = Path.GetFullPath(Args[1]);
if (!File.Exists(input) || input == output)
    Fail("input must exist and output must be a different path");

var resolver = new DefaultAssemblyResolver();
resolver.AddSearchDirectory(Path.GetDirectoryName(input));
foreach (string directory in Args.Skip(2))
    resolver.AddSearchDirectory(Path.GetFullPath(directory));
var reader = new ReaderParameters { AssemblyResolver = resolver };
AssemblyDefinition assembly = AssemblyDefinition.ReadAssembly(input, reader);
if (assembly.Name.Name != "Shabby")
    Fail("expected Shabby, got " + assembly.Name.Name);

SetSingle("System.Reflection.AssemblyFileVersionAttribute", "0.4.3.0", "0.4.2.0");
SetSingle("System.Reflection.AssemblyInformationalVersionAttribute",
    "0.4.3-alpha.0.7+1b22cd42049bed8f813608a543e84125ffc677b6", "0.4.2-arm");
assembly.Write(output);

AssemblyDefinition check = AssemblyDefinition.ReadAssembly(output, reader);
RequireSingle(check, "System.Reflection.AssemblyFileVersionAttribute", "0.4.2.0");
RequireSingle(check, "System.Reflection.AssemblyInformationalVersionAttribute", "0.4.2-arm");
Console.WriteLine("Shabby display version: 0.4.2-arm");

void SetSingle(string attributeName, string expected, string replacement)
{
    CustomAttribute attribute = assembly.CustomAttributes.SingleOrDefault(item => item.AttributeType.FullName == attributeName);
    if (attribute == null || attribute.ConstructorArguments.Count != 1 ||
        (string)attribute.ConstructorArguments[0].Value != expected)
        Fail("unexpected " + attributeName + " input");
    attribute.ConstructorArguments[0] = new CustomAttributeArgument(
        attribute.ConstructorArguments[0].Type, replacement);
}

void RequireSingle(AssemblyDefinition value, string attributeName, string expected)
{
    CustomAttribute attribute = value.CustomAttributes.SingleOrDefault(item => item.AttributeType.FullName == attributeName);
    if (attribute == null || attribute.ConstructorArguments.Count != 1 ||
        (string)attribute.ConstructorArguments[0].Value != expected)
        Fail("output did not retain " + attributeName + " = " + expected);
}

void Fail(string message)
{
    Console.Error.WriteLine(message);
    Environment.Exit(1);
}
