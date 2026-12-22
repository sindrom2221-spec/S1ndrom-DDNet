import { useState } from 'react';
import { S1ndromConfig } from '../config/s1ndromConfig';
import { DdnetScrollbarOption } from './DdnetWidgets';

/**
 * Exact 1:1 port of overlay/ddnet-aim/menus_settings_aim.cpp -> CMenus::RenderSettingsAim
 * Using the exact ColorRGBA constants from lines 15-21.
 */
export function MenusSettingsAim({
  config,
  onUpdate,
  onReset,
}: {
  config: S1ndromConfig;
  onUpdate: <K extends keyof S1ndromConfig>(key: K, value: S1ndromConfig[K]) => void;
  onReset: () => void;
}) {
  const [currentTab, setCurrentTab] = useState(0);
  const tabs = ['AIM', 'VISUALS', 'MISC', 'INFO'];

  const DrawSwitch = ({
    label,
    description,
    value,
    onChange,
  }: {
    label: string;
    description: string;
    value: boolean;
    onChange: (v: boolean) => void;
  }) => (
    <div className="mb-[4px] flex h-[38px] items-center justify-between">
      <div className="min-w-0 pr-3">
        <div className="h-[20px] truncate text-[13px] leading-[20px] text-[#f0f0fa]">{label}</div>
        <div className="h-[18px] truncate text-[9.5px] leading-[18px] text-[#9ca1b5]">
          {description}
        </div>
      </div>
      <button
        type="button"
        onClick={() => onChange(!value)}
        className="relative h-[22px] w-[48px] shrink-0 rounded-[10px] cursor-pointer transition-colors"
        style={{ backgroundColor: value ? 'rgb(122, 56, 242)' : 'rgb(46, 48, 64)' }}
      >
        <span
          className="absolute top-[3px] h-[16px] w-[16px] rounded-[8px] transition-all"
          style={{
            backgroundColor: 'rgb(245, 245, 255)',
            left: value ? 'calc(100% - 19px)' : '3px',
          }}
        />
      </button>
    </div>
  );

  const SectionTitle = ({ title, description }: { title: string; description: string }) => (
    <div className="mb-[10px]">
      <div className="h-[27px] text-[18px] leading-[27px] text-[#f0f0fa]">{title}</div>
      <div className="h-[20px] text-[10px] leading-[20px] text-[#9ca1b5]">{description}</div>
    </div>
  );

  return (
    <div
      className="flex h-full w-full flex-col rounded-[12px] p-[14px]"
      style={{ backgroundColor: 'rgba(14, 15, 22, 0.98)' }}
    >
      {/* Header 44px */}
      <div className="flex h-[44px] shrink-0 items-center">
        <div className="w-[210px] text-[25px] text-[#f0f0fa]">DDNet Aim</div>
        <div className="text-[10px] text-[#f0f0fa]">v0.1 &nbsp;|&nbsp; LOCAL PRACTICE</div>
      </div>
      <div className="h-[8px] shrink-0" />

      <div className="flex flex-1 min-h-0">
        {/* Sidebar 142px */}
        <div className="flex w-[142px] shrink-0 flex-col justify-between">
          <div className="flex flex-col gap-[5px]">
            {tabs.map((label, i) => (
              <button
                key={label}
                type="button"
                onClick={() => setCurrentTab(i)}
                className="festive-btn flex h-[35px] w-full items-center justify-center rounded-[6px] text-[13px] text-[#f0f0fa] cursor-pointer"
                style={{
                  backgroundColor:
                    currentTab === i ? 'rgb(122, 56, 242)' : 'rgba(26, 28, 41, 0.85)',
                }}
              >
                {label}
              </button>
            ))}
          </div>
          <div className="flex h-[72px] items-center justify-center text-[14px] text-[#f0f0fa]">
            DDNet Aim
          </div>
        </div>

        <div className="w-[10px] shrink-0" />

        {/* Content Inner Panel */}
        <div
          className="flex-1 overflow-y-auto rounded-[8px] p-[16px]"
          style={{ backgroundColor: 'rgb(19, 20, 29)' }}
        >
          {currentTab === 0 && (
            <>
              <SectionTitle
                title="AIM TRAINING"
                description="Practice assistance settings. These values are saved in your client config."
              />
              <DrawSwitch
                label="Enable training guide"
                description="Show local practice guidance"
                value={config.cl_aim_practice_enabled}
                onChange={(v) => onUpdate('cl_aim_practice_enabled', v)}
              />
              <DrawSwitch
                label="Practice bots only"
                description="Keep training target selection restricted to bots"
                value={config.cl_aim_practice_bots}
                onChange={(v) => onUpdate('cl_aim_practice_bots', v)}
              />
              <DdnetScrollbarOption
                label="Smoothness"
                value={config.cl_aim_practice_smooth}
                min={0}
                max={100}
                unit="%"
                onChange={(v) => onUpdate('cl_aim_practice_smooth', v)}
                labelWidth={150}
                height={33}
              />
              <div className="h-[3px]" />
              <DdnetScrollbarOption
                label="FOV radius"
                value={config.cl_aim_practice_fov}
                min={30}
                max={500}
                onChange={(v) => onUpdate('cl_aim_practice_fov', v)}
                labelWidth={150}
                height={33}
              />
              <div className="mt-[4px] flex h-[24px] items-center text-[13px] text-[#f0f0fa]">
                Target priority
              </div>
              <div className="grid h-[31px] grid-cols-2 gap-[6px]">
                <button
                  type="button"
                  onClick={() => onUpdate('cl_aim_practice_target_priority', 0)}
                  className="festive-btn rounded-[6px] text-[13px] text-[#f0f0fa] cursor-pointer"
                  style={{
                    backgroundColor:
                      config.cl_aim_practice_target_priority === 0
                        ? 'rgb(122, 56, 242)'
                        : 'rgb(46, 48, 64)',
                  }}
                >
                  Nearest
                </button>
                <button
                  type="button"
                  onClick={() => onUpdate('cl_aim_practice_target_priority', 1)}
                  className="festive-btn rounded-[6px] text-[13px] text-[#f0f0fa] cursor-pointer"
                  style={{
                    backgroundColor:
                      config.cl_aim_practice_target_priority === 1
                        ? 'rgb(122, 56, 242)'
                        : 'rgb(46, 48, 64)',
                  }}
                >
                  Nearest to cursor
                </button>
              </div>
              <div className="h-[8px]" />
              <DrawSwitch
                label="Target lock marker"
                description="Visual lock indicator for practice targets"
                value={config.cl_aim_practice_target_lock}
                onChange={(v) => onUpdate('cl_aim_practice_target_lock', v)}
              />
            </>
          )}

          {currentTab === 1 && (
            <>
              <SectionTitle
                title="VISUALS"
                description="Choose which practice indicators are displayed."
              />
              <DrawSwitch
                label="FOV circle"
                description="Draw the configured search radius"
                value={config.cl_aim_practice_show_fov}
                onChange={(v) => onUpdate('cl_aim_practice_show_fov', v)}
              />
              <DrawSwitch
                label="Target marker"
                description="Show a marker on the selected practice target"
                value={config.cl_aim_practice_show_target}
                onChange={(v) => onUpdate('cl_aim_practice_show_target', v)}
              />
              <DrawSwitch
                label="Enhanced crosshair"
                description="Use the training crosshair style"
                value={config.cl_aim_practice_crosshair}
                onChange={(v) => onUpdate('cl_aim_practice_crosshair', v)}
              />
            </>
          )}

          {currentTab === 2 && (
            <>
              <SectionTitle title="MISC" description="Local client preferences." />
              <button
                type="button"
                onClick={onReset}
                className="festive-btn h-[34px] w-full rounded-[6px] text-[13px] text-[#f0f0fa] cursor-pointer"
                style={{ backgroundColor: 'rgb(46, 48, 64)' }}
              >
                Reset settings
              </button>
            </>
          )}

          {currentTab === 3 && (
            <>
              <SectionTitle
                title="INFORMATION"
                description="DDNet Aim is an experimental local practice interface."
              />
              <p className="mb-[12px] min-h-[54px] text-[12px] leading-[1.4] text-[#f0f0fa]">
                This first stage adds the menu and saved settings only. It does not move your aim
                or automate input.
              </p>
              <p
                className="min-h-[54px] text-[12px] leading-[1.4]"
                style={{ color: 'rgb(148, 87, 255)' }}
              >
                Any future target guidance will be limited to a local practice server and practice
                bots.
              </p>
            </>
          )}
        </div>
      </div>
    </div>
  );
}
