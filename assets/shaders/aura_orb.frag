#version 460 core

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uTime;
uniform float uState;          // 0=Idle, 1=Listening, 2=Thinking, 3=Speaking, 4=Interrupted, 5=BackgroundWorking
uniform float uUserLevel;      // 0.0 ~ 1.0
uniform float uAiLevel;        // 0.0 ~ 1.0
uniform float uInterruptPulse; // 0.0 ~ 1.0 transient shrink rebound
uniform float uBgOrbit;        // 0.0 ~ 1.0 background note writing halo

out vec4 fragColor;

float hash21(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

float noise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  f = f * f * (3.0 - 2.0 * f);
  float a = hash21(i);
  float b = hash21(i + vec2(1.0, 0.0));
  float c = hash21(i + vec2(0.0, 1.0));
  float d = hash21(i + vec2(1.0, 1.0));
  return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
  float value = 0.0;
  float amp = 0.5;
  mat2 rot = mat2(0.80, -0.60, 0.60, 0.80);
  for (int i = 0; i < 4; i++) {
    value += amp * noise(p);
    p = rot * p * 2.02;
    amp *= 0.5;
  }
  return value;
}

void main() {
  vec2 fragCoord = FlutterFragCoord().xy;
  vec2 uv = (fragCoord - 0.5 * uSize) / min(uSize.x, uSize.y);

  float isIdle = 1.0 - step(0.5, abs(uState - 0.0));
  float isListening = 1.0 - step(0.5, abs(uState - 1.0));
  float isThinking = 1.0 - step(0.5, abs(uState - 2.0));
  float isSpeaking = 1.0 - step(0.5, abs(uState - 3.0));
  float isInterrupted = 1.0 - step(0.5, abs(uState - 4.0));
  float isBgWorking = 1.0 - step(0.5, abs(uState - 5.0));

  // Speed and swirl intensity vary smoothly across the 6 standard states
  float swirlSpeed = 0.35 + isListening * 0.25 + isThinking * 1.45 + isSpeaking * 0.70 + isInterrupted * 1.10;
  float t = uTime * swirlSpeed;

  float angle = atan(uv.y, uv.x);
  float dist = length(uv);

  // Rotate coordinates for nebula-like Thinking motion
  float rotAngle = t * (0.25 + isThinking * 1.15);
  mat2 spin = mat2(cos(rotAngle), -sin(rotAngle), sin(rotAngle), cos(rotAngle));
  vec2 spunUv = spin * uv;

  // Organic fluid deformation driven by FBM + voice levels
  float flow = fbm(spunUv * (2.6 + isThinking * 1.3) + vec2(t * 0.45, -t * 0.32));
  float flow2 = fbm(spunUv * 4.2 - vec2(t * 0.55, t * 0.38) + flow * 1.2);
  float swirlRibbon = smoothstep(0.32, 0.78, fbm(spunUv * 3.4 + vec2(-t * 0.4, t * 0.5) + flow));

  // Radius breathing / listening focus / speaking expansion / interrupt contraction
  float baseRadius = 0.255;
  baseRadius += sin(uTime * 1.6) * 0.012 * (isIdle + isBgWorking);
  baseRadius -= 0.020 * isListening;
  baseRadius += uUserLevel * 0.036 * isListening;
  baseRadius += uAiLevel * 0.072 * isSpeaking;
  baseRadius -= uInterruptPulse * 0.058;

  float organicEdge = (flow - 0.5) * (0.042 + uAiLevel * 0.055 * isSpeaking + isThinking * 0.050);
  float harmonicWave = sin(angle * 4.0 + uTime * 3.8) * 0.010 * (uAiLevel * isSpeaking + uUserLevel * isListening);
  float deformedDist = dist - (baseRadius + organicEdge + harmonicWave);

  // Soft volumetric orb body + smooth outer glow that fully reaches 0 before square canvas bounds
  float edgeFade = smoothstep(0.49, 0.31, dist);
  float orbMask = smoothstep(0.035, -0.045, deformedDist);
  float innerGlow = smoothstep(baseRadius * 1.05, 0.0, dist);
  float outerAura = exp(-max(deformedDist, 0.0) * 11.0) * (0.36 + uAiLevel * 0.28 * isSpeaking + uUserLevel * 0.20 * isListening) * edgeFade;

  // Rich, saturated state palettes (straight RGB — never blown out to flat white)
  vec3 idleA = vec3(0.14, 0.62, 0.76);
  vec3 idleB = vec3(0.92, 0.56, 0.34);

  vec3 listenA = vec3(0.10, 0.72, 0.64);
  vec3 listenB = vec3(0.24, 0.50, 0.92);

  vec3 thinkA = vec3(0.48, 0.34, 0.94);
  vec3 thinkB = vec3(0.14, 0.76, 0.84);

  vec3 speakA = vec3(0.96, 0.44, 0.30);
  vec3 speakB = vec3(0.90, 0.28, 0.58);

  vec3 intA = vec3(0.96, 0.66, 0.20);
  vec3 intB = vec3(0.14, 0.78, 0.68);

  vec3 colorA = idleA * (isIdle + isBgWorking) +
                listenA * isListening +
                thinkA * isThinking +
                speakA * isSpeaking +
                intA * isInterrupted;
  vec3 colorB = idleB * (isIdle + isBgWorking) +
                listenB * isListening +
                thinkB * isThinking +
                speakB * isSpeaking +
                intB * isInterrupted;

  // Layered straight RGB inside the orb preserves translucent fluid ribbons
  vec3 orbColor = mix(colorA, colorB, clamp(flow2 * 1.15, 0.0, 1.0));
  orbColor = mix(orbColor, mix(colorB, vec3(0.98, 0.95, 0.90), 0.35), swirlRibbon * 0.45);
  float specular = pow(clamp(1.0 - length(uv - vec2(-0.08, -0.09)) * 3.4, 0.0, 1.0), 2.5) * 0.38;
  orbColor = clamp(orbColor + vec3(1.0, 0.98, 0.94) * specular * innerGlow, 0.0, 1.0);

  // Subtle concentric listening ripples
  float rippleFactor = isListening + isInterrupted * 0.8;
  float rippleWave = sin((dist - uTime * 0.48) * 38.0) * 0.5 + 0.5;
  float rippleBand = smoothstep(baseRadius + 0.015, baseRadius + 0.05, dist) *
                     smoothstep(0.45, baseRadius + 0.05, dist);
  float rippleAlpha = rippleWave * rippleBand * rippleFactor * (0.18 + uUserLevel * 0.55) * edgeFade;

  // Speaking radial energy ring
  float speakRingAlpha = exp(-abs(dist - (baseRadius + 0.05 + uAiLevel * 0.035)) * 42.0) *
                         isSpeaking * (0.22 + uAiLevel * 0.55) * edgeFade;

  // Background note-writing orbiting light particle
  float orbitStrength = max(isBgWorking, uBgOrbit);
  float orbitAngle = uTime * 1.15;
  vec2 orbitPos = vec2(cos(orbitAngle), sin(orbitAngle)) * (baseRadius + 0.13);
  float orbitDist = length(uv - orbitPos);
  float orbitAlpha = clamp(
    (exp(-orbitDist * 28.0) * 0.95 + exp(-abs(dist - (baseRadius + 0.13)) * 90.0) * 0.18) *
    orbitStrength * edgeFade,
    0.0,
    1.0
  );

  // Clean straight-alpha composition -> single premultiply (zero dark muddy halo & zero box edge)
  vec3 finalColor = mix(mix(colorA, colorB, 0.45), orbColor, clamp(orbMask + innerGlow * 0.3, 0.0, 1.0));
  finalColor = mix(finalColor, mix(listenA, vec3(0.85, 0.98, 1.0), 0.35), rippleAlpha * 0.8);
  finalColor = mix(finalColor, mix(speakA, vec3(1.0, 0.92, 0.84), 0.4), speakRingAlpha * 0.8);
  finalColor = mix(finalColor, vec3(1.0, 0.86, 0.48), orbitAlpha);

  float finalAlpha = clamp(max(orbMask, max(outerAura, max(rippleAlpha, max(speakRingAlpha, orbitAlpha)))), 0.0, 1.0);
  // Premultiplied alpha output once and only once
  fragColor = vec4(finalColor * finalAlpha, finalAlpha);
}
