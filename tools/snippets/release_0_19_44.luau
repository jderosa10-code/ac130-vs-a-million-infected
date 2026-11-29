local ds=game:GetService("DataStoreService"):GetDataStore("DevSync_tmp")
local SPS=game.StarterPlayer.StarterPlayerScripts
local out={}
for _,n in ipairs(ds:GetAsync("s44_keys")) do
 local s=SPS:FindFirstChild(n)
 if s then s.Source=ds:GetAsync("s44_"..n) table.insert(out,n) else table.insert(out,"(no "..n..")") end
end
local UI=game.ReplicatedStorage.Convoy.SoundsUI
local NEW={Upgrade=80736831159506,RankUp=3120909354,Gems=8646410774,Radio=8152502771,Unlock=133977339172345,WaveClear=124020670395643}
for n,id in pairs(NEW) do local s=UI:FindFirstChild(n) or Instance.new("Sound") s.Name=n s.SoundId="rbxassetid://"..id s.Volume=0.6 s.Parent=UI end
game.ReplicatedStorage.Convoy:SetAttribute("GameVersion","0.19.44")
return table.concat(out,",")
