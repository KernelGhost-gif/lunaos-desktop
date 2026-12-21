# LunaOS desktop UX direction

## Experience target

The desktop should feel calm, precise, responsive and cohesive: native-quality window management, fluid but restrained motion, consistent typography and spacing, reliable multi-monitor behavior, accessible controls, strong search and predictable keyboard navigation. The goal is comparable craft and polish to leading commercial desktops, not a visual copy of macOS or use of Apple's trademarks/assets.

The shell is a user interface, not a security authority. Every permission decision must be enforced by the app broker and kernel.

## Platform direction

- Wayland-first with a small, unprivileged compositor/shell boundary.
- No shared unrestricted X11 display server for untrusted apps. Legacy compatibility must be isolated separately.
- Use typed portals for file chooser, screenshot/screen sharing, camera, microphone, location, notifications and removable devices.
- Keep app identity visible in permission dialogs, activity indicators and the privacy dashboard.
- Integrate with PipeWire for mediated media access and with a filtered session IPC design.
- Make accessibility, high-DPI scaling, keyboard navigation, screen readers, contrast and reduced-motion settings first-class requirements.

## Interaction principles

1. **One coherent shell:** launcher, dock/task switcher, workspaces, notification center, quick settings and system search share one design system.
2. **Motion with purpose:** animations communicate focus, transitions and spatial context. Reduced-motion settings disable nonessential effects.
3. **Fast by default:** startup, search, window switching and common settings should remain responsive under background workloads.
4. **Consistent application identity:** the same app name, icon, publisher, package digest and permission set are displayed across installation, launch and system settings.
5. **Explicit grants:** permission prompts identify the exact resource, purpose, duration and app. No dark patterns, preselected broad access or misleading button labels.
6. **Revocation is discoverable:** users can review and revoke file, camera, microphone, screen, clipboard, network and device grants from one privacy center.
7. **No hidden capture:** visible indicators show active camera, microphone and screen capture. A user can stop a session without opening the app.
8. **Predictable compatibility:** an app that requests unsupported permissions or kernel facilities is blocked with a clear explanation, not silently given more access.

## Permission dialog requirements

Every prompt must show:
- verified publisher and package identity (or clearly label an unsigned/unverified app);
- resource requested and the exact scope;
- why the app requested it, if declared in its signed manifest;
- duration: one-time, session, or persistent;
- whether the grant can be revoked immediately;
- the least-privileged option as the default.

The shell must not be able to forge a grant. The broker validates an authorization token bound to the app identity, resource and expiry. A permission change that broadens sandbox authority takes effect on a fresh app launch; the existing process cannot simply ask the UI to remove its Landlock or seccomp restrictions.

## Visual design system

Use an original LunaOS design language with:
- a restrained neutral base, clear semantic accent colors and high contrast states;
- consistent type scale, icon geometry, corner radii and spacing tokens;
- composited translucent surfaces only where they remain legible and performant;
- subtle shadows, clear focus rings and a disciplined motion curve system;
- system-wide light/dark themes, accent choices and reduced-transparency support;
- coherent empty, loading, offline, permission-denied and recovery states.

## Quality gates

The shell is not considered release-ready until there are automated screenshot/regression tests at common resolutions and scaling factors, keyboard-only workflows, screen-reader audits, reduced-motion checks, multi-monitor hotplug tests, suspend/resume tests, GPU-reset recovery and usability testing with permission prompts. Performance must be measured on supported reference hardware rather than inferred from a development workstation.
