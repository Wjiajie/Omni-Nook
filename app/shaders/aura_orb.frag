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

  // Radius breathing / listening focus / speaking expansion / interrupt contraction
  float baseRadius = 0.26;
  baseRadius += sin(uTime * 1.6) * 0.014 * (isIdle + isBgWorking);
  baseRadius -= 0.022 * isListening;
  baseRadius += uUserLevel * 0.040 * isListening;
  baseRadius += uAiLevel * 0.085 * isSpeaking;
  baseRadius -= uInterruptPulse * 0.065;

  float organicEdge = (flow - 0.5) * (0.045 + uAiLevel * 0.065 * isSpeaking + isThinking * 0.055);
  float harmonicWave = sin(angle * 4.0 + uTime * 3.8) * 0.012 * (uAiLevel * isSpeaking + uUserLevel * isListening);
  float deformedDist = dist - (baseRadius + organicEdge + harmonicWave);

  // Soft volumetric orb core + inner plasma ribbons
  float orbMask = smoothstep(0.09, -0.06, deformedDist);
  float innerGlow = exp(-max(deformedDist + 0.06, 0.0) * 9.5);
  float outerAura = exp(-max(deformedDist, 0.0) * 4.2) * (0.55 + uAiLevel * 0.45 * isSpeaking + uUserLevel * 0.30 * isListening);

  // State-specific palette (warm sanctuary aesthetic)
  vec3 idleA = vec3(0.24, 0.66, 0.78);
  vec3 idleB = vec3(0.95, 0.66, 0.46);

  vec3 listenA = vec3(0.16, 0.80, 0.72);
  vec3 listenB = vec3(0.36, 0.58, 0.98);

  vec3 thinkA = vec3(0.56, 0.44, 0.98);
  vec3 thinkB = vec3(0.22, 0.84, 0.90);

  vec3 speakA = vec3(1.00, 0.58, 0.38);
  vec3 speakB = vec3(0.96, 0.34, 0.64);

  vec3 intA = vec3(1.00, 0.76, 0.32);
  vec3 intB = vec3(0.24, 0.88, 0.78);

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

  vec3 fluidColor = mix(colorA, colorB, clamp(flow2 * 1.25, 0.0, 1.0));
  vec3 highlight = vec3(1.0, 0.97, 0.94) * pow(clamp(1.0 - dist * 2.1 + flow * 0.35, 0.0, 1.0), 3.0) * 0.42;

  // Concentric listening ripples driven by userAudioLevel
  float rippleFactor = isListening + isInterrupted * 0.8;
  float rippleWave = sin((dist - uTime * 0.48) * 38.0) * 0.5 + 0.5;
  float rippleBand = smoothstep(baseRadius + 0.01, baseRadius + 0.05, dist) *
                     smoothstep(baseRadius + 0.24, baseRadius + 0.05, dist);
  float ripple = rippleWave * rippleBand * rippleFactor * (0.18 + uUserLevel * 0.75);

  // Speaking radial energy ring
  float speakRing = exp(-abs(dist - (baseRadius + 0.055 + uAiLevel * 0.04)) * 36.0) *
                    isSpeaking * (0.25 + uAiLevel * 0.75);

  // Background note-writing orbiting light particle
  float orbitStrength = max(isBgWorking, uBgOrbit);
  float orbitAngle = uTime * 1.15;
  vec2 orbitPos = vec2(cos(orbitAngle), sin(orbitAngle)) * (baseRadius + 0.14);
  float orbitDist = length(uv - orbitPos);
  float orbitParticle = exp(-orbitDist * 26.0) * orbitStrength * 1.25;
  float orbitTrail = exp(-abs(dist - (baseRadius + 0.14)) * 90.0) * orbitStrength * 0.16;

  vec3 col = fluidColor * (orbMask * 0.92 + innerGlow * 0.55 + outerAura * 0.65);
  col += highlight * orbMask;
  col += mix(listenA, vec3(0.85, 0.98, 1.0), 0.4) * ripple;
  col += mix(speakA, vec3(1.0, 0.92, 0.85), 0.5) * speakRing;
  col += vec3(1.0, 0.88, 0.58) * (orbitParticle + orbitTrail);

  float alpha = clamp(orbMask + outerAura * 0.82 + ripple * 0.7 + speakRing * 0.8 + orbitParticle + orbitTrail, 0.0, 1.0);
  // Premultiplied output for clean Flutter Canvas compositing
  fragColor = vec4(col * alpha, alpha);
}
