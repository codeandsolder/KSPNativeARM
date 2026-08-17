#include "hlslcc.h"

#include <fstream>
#include <iostream>
#include <iterator>
#include <string>

class Diagnostics final : public HLSLccReflection
{
public:
    void OnDiagnostics(const std::string& message, int line, bool isError) override
    {
        std::cerr << (isError ? "error" : "warning") << ":" << line << ": " << message << '\n';
    }
};

int main(int argc, char** argv)
{
    if (argc != 2)
    {
        std::cerr << "usage: hlslcc_to_metal SHADER.dxbc\n";
        return 2;
    }

    std::ifstream input(argv[1], std::ios::binary);
    std::string bytecode((std::istreambuf_iterator<char>(input)), std::istreambuf_iterator<char>());
    if (!input || bytecode.empty())
    {
        std::cerr << "could not read " << argv[1] << '\n';
        return 2;
    }

    HLSLccSamplerPrecisionInfo precisions;
    Diagnostics diagnostics;
    GLSLShader result;
    const unsigned flags = HLSLCC_FLAG_INCLUDE_INSTRUCTIONS_COMMENTS;
    if (!TranslateHLSLFromMem(
            bytecode.data(), flags, LANG_METAL, nullptr, nullptr, precisions, diagnostics, &result))
    {
        std::cerr << "HLSLcc translation failed\n";
        return 1;
    }

    std::cout << result.sourceCode;
}
