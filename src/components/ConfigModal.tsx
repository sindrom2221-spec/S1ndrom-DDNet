import { useState } from 'react';
import { Check, Copy, Download, X } from 'lucide-react';
import { KeyBindsMap, S1ndromConfig, generateAutoexecCfg } from '../config/s1ndromConfig';

interface ConfigModalProps {
  config: S1ndromConfig;
  binds: KeyBindsMap;
  onClose: () => void;
}

export function ConfigModal({ config, binds, onClose }: ConfigModalProps) {
  const [copied, setCopied] = useState(false);
  const cfgText = generateAutoexecCfg(config, binds);

  const handleCopy = async () => {
    try {
      await navigator.clipboard.writeText(cfgText);
      setCopied(true);
      setTimeout(() => setCopied(false), 1800);
    } catch {
      // clipboard blocked fallback ignored
    }
  };

  const handleDownload = () => {
    const blob = new Blob([cfgText], { type: 'text/plain;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = 's1ndrom_autoexec.cfg';
    a.click();
    URL.revokeObjectURL(url);
  };

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/70 p-4 backdrop-blur-sm">
      <div className="flex max-h-[85vh] w-full max-w-2xl flex-col overflow-hidden rounded-xl border border-white/10 bg-[#0e0f16] shadow-2xl">
        <div className="flex items-center justify-between border-b border-white/8 px-4 py-3">
          <div>
            <h2 className="text-[14px] font-semibold text-white">Export DDNet Config</h2>
            <p className="text-[11px] text-[#8b90a6]">
              Ready for your DDNet 20.3 <code className="font-mono text-[#b48eff]">autoexec.cfg</code>{' '}
              with packed HSLA color integers.
            </p>
          </div>
          <button
            type="button"
            onClick={onClose}
            className="rounded-lg p-1.5 text-[#8b90a6] hover:bg-white/8 hover:text-white"
          >
            <X className="h-4 w-4" />
          </button>
        </div>

        <pre className="flex-1 overflow-auto bg-[#090a10] p-4 font-mono text-[11.5px] leading-relaxed text-[#cfd4eb]">
          {cfgText}
        </pre>

        <div className="flex items-center justify-end gap-2 border-t border-white/8 px-4 py-3">
          <button
            type="button"
            onClick={handleCopy}
            className="flex items-center gap-1.5 rounded-lg border border-white/12 bg-[#1a1d2c] px-3 py-1.5 text-[12px] font-medium text-white hover:bg-[#24283d]"
          >
            {copied ? <Check className="h-3.5 w-3.5 text-[#1fff80]" /> : <Copy className="h-3.5 w-3.5" />}
            {copied ? 'Copied' : 'Copy'}
          </button>
          <button
            type="button"
            onClick={handleDownload}
            className="flex items-center gap-1.5 rounded-lg bg-[#7a38f2] px-3 py-1.5 text-[12px] font-semibold text-white hover:bg-[#8c4eff]"
          >
            <Download className="h-3.5 w-3.5" />
            Download .cfg
          </button>
        </div>
      </div>
    </div>
  );
}
